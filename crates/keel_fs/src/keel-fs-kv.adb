--  SPDX-License-Identifier: Apache-2.0
with Keel.FS.Bytes; use Keel.FS.Bytes;
with Keel.FS.CRC;

package body Keel.FS.KV
  with SPARK_Mode
is
   use type Keel.Flash.Byte_Array;

   --  A sector starts with its header: "KeelKV01", the generation,
   --  and a CRC-32 of those twelve bytes
   Magic : constant Byte_Array (0 .. 7) :=
     [16#4B#, 16#65#, 16#65#, 16#6C#, 16#4B#, 16#56#, 16#30#, 16#31#];

   --  A record: key length, value length, kind, zero, the CRC-32 of
   --  those four bytes and the key and value, then the key and the
   --  value, padded with 0xFF to a whole number of program units
   Has_Value : constant Byte := 16#5A#;
   Is_Gone : constant Byte := 16#D1#;
   Max_Record : constant := 8 + Max_Key + Max_Value;
   subtype Record_Buffer is Byte_Array (0 .. Max_Record - 1);
   subtype Record_Size is Positive range 8 .. Max_Record;
   subtype Unit is Byte_Array (0 .. 7);

   function Padded (N : Natural) return Natural is
     ((N + 7) / 8 * 8)
     with Pre => N <= Max_Key + Max_Value;

   function Sane (H : Unit) return Boolean is
     (H (0) in 1 .. Max_Key and then H (1) <= Max_Value
      and then H (2) in Has_Value | Is_Gone and then H (3) = 0);

   function Size_Of (H : Unit) return Record_Size is
     (8 + Padded (Natural (H (0)) + Natural (H (1))))
     with Pre => Sane (H);

   function Base (Sector : Natural) return Natural is
     (Sector * Flash.Sector_Size)
     with Pre => Geometry_OK and then Sector < Flash.Sectors;

   function Blank (A : Byte_Array) return Boolean is
     (for all B of A => B = Keel.Flash.Erased);

   --  The valid generation in Sector's header, if there is one
   procedure Read_Generation
     (Sector : Natural; Valid : out Boolean; Gen : out Unsigned_32)
     with Pre => Geometry_OK and then Sector < Flash.Sectors
   is
      H : Byte_Array (0 .. Header_Size - 1);
   begin
      Flash.Read (Base (Sector), H);
      Gen := Get_32 (H, 8);
      Valid := H (0 .. 7) = Magic
        and then Get_32 (H, 12) = CRC.CRC32 (H (0 .. 11));
   end Read_Generation;

   procedure Write_Header
     (Sector : Natural; Gen : Unsigned_32; Stat : out Result)
     with Pre => Geometry_OK and then Sector < Flash.Sectors
   is
      H : Byte_Array (0 .. Header_Size - 1) := [others => 0];
      St : Status;
   begin
      H (0 .. 7) := Magic;
      Put_32 (H, 8, Gen);
      Put_32 (H, 12, CRC.CRC32 (H (0 .. 11)));
      Flash.Program (Base (Sector), H, St);
      Stat := (if St = Ok then Ok else Device_Error);
   end Write_Header;

   --  Read the record at P of Sector into R; Good if its CRC matches
   procedure Read_Record
     (Sector : Natural;
      P : Natural;
      H : Unit;
      R : out Record_Buffer;
      Good : out Boolean)
     with Pre => Geometry_OK and then Sector < Flash.Sectors
                 and then Sane (H)
                 and then P <= Flash.Sector_Size - Size_Of (H),
          Post => (if Good then R (0 .. 7) = H)
   is
      N : constant Record_Size := Size_Of (H);
      Data : constant Natural := Natural (H (0)) + Natural (H (1));
   begin
      R := [others => Keel.Flash.Erased];
      Flash.Read (Base (Sector) + P, R (0 .. N - 1));
      Good := R (0 .. 7) = H
        and then Get_32 (R, 4)
          = CRC.Finish (CRC.Update (CRC.Update (CRC.Start, R (0 .. 3)),
                                    R (8 .. 7 + Data)));
   end Read_Record;

   function Same_Key (R : Record_Buffer; Key : String) return Boolean
   is (Natural (R (0)) = Key'Length
       and then (for all I in 0 .. Key'Length - 1 =>
                   R (8 + I) = Character'Pos (Key (Key'First + I))))
     with Pre => Key'Length in 1 .. Max_Key;

   --  The key of a record, as a string
   function Key_Of (R : Record_Buffer) return String
     with Pre => R (0) in 1 .. Max_Key,
          Post => Key_Of'Result'First = 1
                  and then Key_Of'Result'Length = Natural (R (0))
   is
      K : String (1 .. Natural (R (0)));
   begin
      for I in K'Range loop
         K (I) := Character'Val (R (7 + I));
      end loop;
      return K;
   end Key_Of;

   --  Walk Sector's records from the header. Stop is where they end:
   --  at erased flash, or at a header that makes no sense
   procedure Scan
     (Sector : Natural;
      Stop : out Natural;
      Sound : out Boolean;
      Torn : out Natural)
     with Pre => Geometry_OK and then Sector < Flash.Sectors,
          Post => Stop in Header_Size .. Flash.Sector_Size
                  and then Keel.Flash.Aligned (Stop)
   is
      P : Natural := Header_Size;
      H : Unit;
      R : Record_Buffer;
      Good : Boolean;
   begin
      Sound := True;
      Torn := 0;
      while P <= Flash.Sector_Size - 8 loop
         pragma Loop_Invariant
           (P >= Header_Size and then Keel.Flash.Aligned (P));
         pragma Loop_Variant (Increases => P);
         Flash.Read (Base (Sector) + P, H);
         exit when Blank (H);
         if not Sane (H) or else Size_Of (H) > Flash.Sector_Size - P
         then
            Sound := False;
            exit;
         end if;
         --  Only Good matters here, not the record
         pragma Warnings
           (GNATprove, Off, """R"" is set by*", Reason => "Good only");
         Read_Record (Sector, P, H, R, Good);
         pragma Warnings (GNATprove, On, """R"" is set by*");
         if not Good and then Torn < Natural'Last then
            Torn := Torn + 1;
         end if;
         P := P + Size_Of (H);
      end loop;
      Stop := Natural'Min (P, Flash.Sector_Size);
   end Scan;

   procedure Mount (S : in out Store; Stat : out Result) is
      Found : Boolean := False;
      Valid : Boolean;
      Gen : Unsigned_32;
      Sound : Boolean;
   begin
      S.Mounted := False;
      for Sector in 0 .. Flash.Sectors - 1 loop
         Read_Generation (Sector, Valid, Gen);
         if Valid and then (not Found or else Gen > S.Generation) then
            Found := True;
            S.Active := Sector;
            S.Generation := Gen;
         end if;
      end loop;
      if not Found then
         Format (S, Stat);
         return;
      end if;
      Scan (S.Active, S.End_Pos, Sound, S.Torn);
      --  After a header that makes no sense, nothing more is written
      --  here: the next Put compacts first
      S.Write_Pos := (if Sound then S.End_Pos else Flash.Sector_Size);
      S.Mounted := True;
      Stat := Ok;
   end Mount;

   procedure Format (S : in out Store; Stat : out Result) is
      St : Status;
   begin
      S.Mounted := False;
      for Sector in 0 .. Flash.Sectors - 1 loop
         Flash.Erase (Sector, St);
         if St /= Ok then
            Stat := Device_Error;
            return;
         end if;
      end loop;
      Write_Header (0, 1, Stat);
      if Stat = Ok then
         S.Active := 0;
         S.Generation := 1;
         S.End_Pos := Header_Size;
         S.Write_Pos := Header_Size;
         S.Torn := 0;
         S.Mounted := True;
      end if;
   end Format;

   --  Where the newest valid record for Key is in the active sector,
   --  from From on, or Natural'Last
   function Newest (S : Store; Key : String; From : Natural)
     return Natural
     with Pre => Geometry_OK and then Is_Mounted (S)
                 and then Key'Length in 1 .. Max_Key
   is
      P : Natural := From;
      Last : Natural := Natural'Last;
      H : Unit;
      R : Record_Buffer;
      Good : Boolean;
   begin
      while P < S.End_Pos and then P <= Flash.Sector_Size - 8 loop
         pragma Loop_Variant (Increases => P);
         Flash.Read (Base (S.Active) + P, H);
         exit when not Sane (H)
           or else Size_Of (H) > Flash.Sector_Size - P;
         Read_Record (S.Active, P, H, R, Good);
         if Good and then Same_Key (R, Key) then
            Last := P;
         end if;
         P := P + Size_Of (H);
      end loop;
      return Last;
   end Newest;

   procedure Get
     (S : Store;
      Key : String;
      Value : out Value_Buffer;
      Length : out Natural;
      Stat : out Result)
   is
      P : Natural;
      H : Unit;
      R : Record_Buffer;
      Good : Boolean;
   begin
      Value := [others => 0];
      Length := 0;
      if Key'Length not in 1 .. Max_Key then
         Stat := Bad_Name;
         return;
      end if;
      P := Newest (S, Key, Header_Size);
      if P > Flash.Sector_Size - 8 then
         Stat := Not_Found;
         return;
      end if;
      Flash.Read (Base (S.Active) + P, H);
      if not Sane (H) or else Size_Of (H) > Flash.Sector_Size - P then
         Stat := Corrupt;
         return;
      end if;
      Read_Record (S.Active, P, H, R, Good);
      if not Good then
         Stat := Corrupt;
      elsif R (2) = Is_Gone then
         Stat := Not_Found;
      else
         Length := Natural (R (1));
         Value (0 .. Length - 1) :=
           R (8 + Natural (R (0)) .. 7 + Natural (R (0)) + Length);
         Stat := Ok;
      end if;
   end Get;

   --  Copy the newest value of every key into the next sector, then
   --  write its header: until that last write, Mount still finds the
   --  old sector, whole
   procedure Compact (S : in out Store; Stat : out Result)
     with Pre => Geometry_OK and then Is_Mounted (S),
          Post => Is_Mounted (S)
   is
      Target : constant Natural := (S.Active + 1) mod Flash.Sectors;
      P : Natural := Header_Size;
      Q : Natural := Header_Size;
      H : Unit;
      R : Record_Buffer;
      Good : Boolean;
      St : Status;
   begin
      Flash.Erase (Target, St);
      if St /= Ok then
         Stat := Device_Error;
         return;
      end if;
      while P < S.End_Pos and then P <= Flash.Sector_Size - 8 loop
         pragma Loop_Invariant
           (Q in Header_Size .. P and then Keel.Flash.Aligned (Q)
            and then Is_Mounted (S));
         pragma Loop_Variant (Increases => P);
         Flash.Read (Base (S.Active) + P, H);
         exit when not Sane (H)
           or else Size_Of (H) > Flash.Sector_Size - P;
         Read_Record (S.Active, P, H, R, Good);
         if Good and then R (2) = Has_Value
           and then Newest (S, Key_Of (R), P) = P
         then
            Flash.Program (Base (Target) + Q, R (0 .. Size_Of (H) - 1),
                           St);
            if St /= Ok then
               Stat := Device_Error;
               return;
            end if;
            Q := Q + Size_Of (H);
         end if;
         P := P + Size_Of (H);
      end loop;
      Write_Header (Target, S.Generation + 1, Stat);
      if Stat = Ok then
         S.Active := Target;
         S.Generation := S.Generation + 1;
         S.End_Pos := Q;
         S.Write_Pos := Q;
      end if;
   end Compact;

   --  Append a record for Key, compacting first if it doesn't fit
   procedure Append
     (S : in out Store;
      Key : String;
      Kind : Byte;
      Value : Byte_Array;
      Stat : out Result)
     with Pre => Geometry_OK and then Is_Mounted (S)
                  and then Key'Length in 1 .. Max_Key
                  and then Value'Length <= Max_Value,
          Post => Is_Mounted (S)
   is
      Data : constant Natural := Key'Length + Value'Length;
      N : constant Record_Size := 8 + Padded (Data);
      R : Record_Buffer := [others => Keel.Flash.Erased];
      Back : Record_Buffer := [others => Keel.Flash.Erased];
      St : Status;
   begin
      R (0) := Byte (Key'Length);
      R (1) := Byte (Value'Length);
      R (2) := Kind;
      R (3) := 0;
      for I in 0 .. Key'Length - 1 loop
         R (8 + I) := Character'Pos (Key (Key'First + I));
      end loop;
      for I in 0 .. Value'Length - 1 loop
         R (8 + Key'Length + I) := Value (Value'First + I);
      end loop;
      Put_32 (R, 4, CRC.Finish (CRC.Update
        (CRC.Update (CRC.Start, R (0 .. 3)), R (8 .. 7 + Data))));

      --  Room, and erased: a cut write can leave bytes programmed
      --  past the last record Mount could read
      for Attempt in 1 .. 2 loop
         pragma Loop_Invariant (Is_Mounted (S));
         if S.Write_Pos <= Flash.Sector_Size - N then
            Flash.Read
              (Base (S.Active) + S.Write_Pos, Back (0 .. N - 1));
            exit when Blank (Back (0 .. N - 1));
         end if;
         if Attempt = 2 then
            Stat := Full;
            return;
         end if;
         Compact (S, Stat);
         if Stat /= Ok then
            return;
         end if;
      end loop;
      if S.Write_Pos > Flash.Sector_Size - N then
         Stat := Full;
         return;
      end if;

      Flash.Program (Base (S.Active) + S.Write_Pos, R (0 .. N - 1), St);
      --  Whatever happened, those bytes are no longer erased
      S.Write_Pos := S.Write_Pos + N;
      if S.End_Pos = S.Write_Pos - N then
         S.End_Pos := S.Write_Pos;
      end if;
      if St /= Ok then
         Stat := Device_Error;
         return;
      end if;
      Flash.Read (Base (S.Active) + S.Write_Pos - N, Back (0 .. N - 1));
      Stat := (if Back (0 .. N - 1) = R (0 .. N - 1) then Ok
               else Device_Error);
   end Append;

   procedure Put
     (S : in out Store;
      Key : String;
      Value : Byte_Array;
      Stat : out Result) is
   begin
      if Key'Length not in 1 .. Max_Key
        or else Value'Length > Max_Value
      then
         Stat := Bad_Name;
         return;
      end if;
      Append (S, Key, Has_Value, Value, Stat);
   end Put;

   procedure Delete (S : in out Store; Key : String; Stat : out Result)
   is
      Empty : constant Byte_Array (1 .. 0) := [others => 0];
   begin
      if Key'Length not in 1 .. Max_Key then
         Stat := Bad_Name;
         return;
      end if;
      Append (S, Key, Is_Gone, Empty, Stat);
   end Delete;

   procedure Iterate (S : Store) is
      P : Natural := Header_Size;
      H : Unit;
      R : Record_Buffer;
      Good : Boolean;
   begin
      while P < S.End_Pos and then P <= Flash.Sector_Size - 8 loop
         pragma Loop_Variant (Increases => P);
         Flash.Read (Base (S.Active) + P, H);
         exit when not Sane (H)
           or else Size_Of (H) > Flash.Sector_Size - P;
         Read_Record (S.Active, P, H, R, Good);
         if Good and then R (2) = Has_Value
           and then Newest (S, Key_Of (R), P) = P
         then
            Visit (Key_Of (R),
                   R (8 + Natural (R (0))
                      .. 7 + Natural (R (0)) + Natural (R (1))));
         end if;
         P := P + Size_Of (H);
      end loop;
   end Iterate;
end Keel.FS.KV;
