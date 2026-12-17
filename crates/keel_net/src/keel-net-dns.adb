--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.DNS
  with SPARK_Mode
is
   function Name_Character (C : Character) return Boolean is
     (C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '-' | '_');

   function Valid_Name (Name : String) return Boolean is
      Label : Natural := 0;
   begin
      if Name'Length = 0 or else Name'Length > Max_Name then
         return False;
      end if;
      for C of Name loop
         pragma Loop_Invariant (Label <= Max_Label);
         if C = '.' then
            if Label = 0 then
               return False;
            end if;
            Label := 0;
         elsif Name_Character (C) and then Label < Max_Label then
            Label := Label + 1;
         else
            return False;
         end if;
      end loop;
      return Label > 0;
   end Valid_Name;

   procedure Build_Query
     (Id : Unsigned_16; Name : String;
      Output : out Byte_Array; Length : out Natural; Stat : out Net_Status)
   is
      Start : Natural;        --  offset of the current label's length
      Count : Natural := 0;
      F : Natural;
   begin
      Output := [others => 0];
      Length := 0;
      if not Valid_Name (Name) then
         Stat := Invalid_Config;
         return;
      end if;
      if Output'Length < Query_Length (Name) then
         Stat := No_Resources;
         return;
      end if;
      F := Output'First;
      --  Header, section 4.1.1: ID, RD set, QDCOUNT 1
      Output (F)     := Byte (Shift_Right (Id, 8));
      Output (F + 1) := Byte (Id and 16#FF#);
      Output (F + 2) := 16#01#;
      Output (F + 5) := 1;
      --  QNAME, section 4.1.2: each label behind its length
      Start := 12;
      for K in 0 .. Name'Length - 1 loop
         pragma Loop_Invariant (Start in 12 .. 12 + K and then Count <= K);
         if Name (Name'First + K) = '.' then
            Output (F + Start) := Byte (Count mod 256);
            Start := 13 + K;
            Count := 0;
         else
            Output (F + 13 + K) := Character'Pos (Name (Name'First + K));
            Count := Count + 1;
         end if;
      end loop;
      Output (F + Start) := Byte (Count mod 256);
      --  The root label is already 0; QTYPE A = 1, QCLASS IN = 1
      Output (F + Name'Length + 15) := 1;
      Output (F + Name'Length + 17) := 1;
      Length := Query_Length (Name);
      Stat := Ok;
   end Build_Query;

   function U16 (Input : Byte_Array; Pos : Natural) return Unsigned_16 is
     (Shift_Left (Unsigned_16 (Input (Input'First + Pos)), 8)
      or Unsigned_16 (Input (Input'First + Pos + 1)))
     with Pre => Input'Length >= 2 and then Pos <= Input'Length - 2;

   --  Past one encoded name, section 4.1.4: labels end at a zero
   --  length or a two-byte pointer. Label types 01 and 10 are reserved.
   procedure Skip_Name
     (Input : Byte_Array; Pos : in out Natural; Good : out Boolean)
     with Pre  => Pos <= Input'Length,
          Post => Pos <= Input'Length
   is
      L : Byte;
   begin
      Good := False;
      while Pos < Input'Length loop
         pragma Loop_Invariant (Pos < Input'Length);
         pragma Loop_Variant (Increases => Pos);
         L := Input (Input'First + Pos);
         if L = 0 then
            Pos := Pos + 1;
            Good := True;
            return;
         elsif L >= 16#C0# then
            if Input'Length - Pos < 2 then
               return;
            end if;
            Pos := Pos + 2;
            Good := True;
            return;
         elsif L >= 16#40# or else Input'Length - Pos - 1 < Natural (L) then
            return;
         end if;
         Pos := Pos + 1 + Natural (L);
      end loop;
   end Skip_Name;

   procedure Parse_Response
     (Input : Byte_Array; Id : Unsigned_16;
      Address : out IPv4_Address; TTL : out Unsigned_32;
      Stat : out Net_Status)
   is
      Pos : Natural := 12;
      Good : Boolean;
      Questions, Answers : Unsigned_16;
      Kind, Class, Data_Length : Unsigned_16;
   begin
      Address := Any_Address;
      TTL := 0;
      if Input'Length < 12 or else U16 (Input, 0) /= Id
        or else Input (Input'First + 2) < 16#80#     --  QR: a response
      then
         Stat := Protocol_Error;
         return;
      end if;
      if (Input (Input'First + 2) and 16#02#) /= 0 then
         Stat := Not_Supported;                      --  TC
         return;
      end if;
      case Input (Input'First + 3) and 16#0F# is     --  RCODE
         when 0 => null;
         when 3 =>
            Stat := Name_Not_Resolved;
            return;
         when others =>
            Stat := Io_Error;
            return;
      end case;
      Questions := U16 (Input, 4);
      Answers := U16 (Input, 6);

      for Q in 1 .. Questions loop
         pragma Loop_Invariant (Pos <= Input'Length);
         Skip_Name (Input, Pos, Good);
         if not Good or else Input'Length - Pos < 4 then
            Stat := Protocol_Error;
            return;
         end if;
         Pos := Pos + 4;
      end loop;

      --  Resource records, section 4.1.3
      for A in 1 .. Answers loop
         pragma Loop_Invariant (Pos <= Input'Length);
         Skip_Name (Input, Pos, Good);
         if not Good or else Input'Length - Pos < 10 then
            Stat := Protocol_Error;
            return;
         end if;
         Kind := U16 (Input, Pos);
         Class := U16 (Input, Pos + 2);
         Data_Length := U16 (Input, Pos + 8);
         if Input'Length - Pos - 10 < Natural (Data_Length) then
            Stat := Protocol_Error;
            return;
         end if;
         if Kind = 1 and then Class = 1 and then Data_Length = 4 then
            TTL := Shift_Left (Unsigned_32 (U16 (Input, Pos + 4)), 16)
                   or Unsigned_32 (U16 (Input, Pos + 6));
            for K in 1 .. 4 loop
               Address (K) := Input (Input'First + Pos + 9 + K);
            end loop;
            Stat := Ok;
            return;
         end if;
         Pos := Pos + 10 + Natural (Data_Length);
      end loop;
      Stat := Name_Not_Resolved;
   end Parse_Response;
end Keel.Net.DNS;
