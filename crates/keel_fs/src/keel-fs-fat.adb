--  SPDX-License-Identifier: Apache-2.0
with Keel.Flash;
with Keel.FS.Bytes; use Keel.FS.Bytes;

package body Keel.FS.FAT is
   use type Keel.Flash.Byte_Array;

   Entry_Size : constant := 32;
   Per_Block : constant := Block_Size / Entry_Size;
   Attr_Volume : constant Byte := 16#08#;
   Attr_Dir : constant Byte := 16#10#;
   Attr_File : constant Byte := 16#20#;
   Attr_Long : constant Byte := 16#0F#;
   Free_Mark : constant Byte := 16#E5#;

   ---------------------------------------------------------------
   --  The one-block cache: every block goes through it
   ---------------------------------------------------------------

   procedure Flush
     (V : in out Volume; D : in out Disk.Device; Stat : out Result)
   is
      St : Status;
   begin
      Stat := Ok;
      if V.Valid and then V.Dirty then
         Disk.Write (D, V.Cached, V.Cache, St);
         if St = Ok then
            V.Dirty := False;
         else
            Stat := Device_Error;
         end if;
      end if;
   end Flush;

   procedure Load
     (V : in out Volume;
      D : in out Disk.Device;
      N : Block_Number;
      Stat : out Result)
   is
      St : Status;
   begin
      if V.Valid and then V.Cached = N then
         Stat := Ok;
         return;
      end if;
      Flush (V, D, Stat);
      if Stat /= Ok then
         return;
      end if;
      V.Valid := False;
      Disk.Read (D, N, V.Cache, St);
      if St /= Ok then
         Stat := Device_Error;
         return;
      end if;
      V.Cached := N;
      V.Valid := True;
   end Load;

   --  Start block N afresh, as zeros, without reading it
   procedure Fresh
     (V : in out Volume;
      D : in out Disk.Device;
      N : Block_Number;
      Stat : out Result) is
   begin
      Flush (V, D, Stat);
      if Stat /= Ok then
         return;
      end if;
      V.Cache := [others => 0];
      V.Cached := N;
      V.Valid := True;
      V.Dirty := True;
   end Fresh;

   --  Write the cached block now
   procedure Commit
     (V : in out Volume; D : in out Disk.Device; Stat : out Result) is
   begin
      V.Dirty := True;
      Flush (V, D, Stat);
   end Commit;

   ---------------------------------------------------------------
   --  Clusters and the FAT
   ---------------------------------------------------------------

   function In_Range (V : Volume; C : Unsigned_32) return Boolean is
     (C >= 2 and then C <= V.Count + 1);

   function First_Block (V : Volume; C : Unsigned_32)
     return Block_Number is
     (V.Start + V.Data_Block
      + (C - 2) * Unsigned_32 (V.Per_Cluster));

   function End_Mark (V : Volume) return Unsigned_32 is
     (if V.Format = FAT16 then 16#FFFF# else 16#0FFF_FFFF#);

   --  The FAT entry of cluster C, in copy Copy: its block and offset
   procedure Locate
     (V : Volume;
      C : Unsigned_32;
      Copy : Unsigned_32;
      N : out Block_Number;
      Offset : out Natural)
   is
      Bytes : constant Unsigned_32 :=
        C * (if V.Format = FAT16 then 2 else 4);
   begin
      N := V.Start + V.Reserved + Copy * V.FAT_Blocks
        + Bytes / Block_Size;
      Offset := Natural (Bytes mod Block_Size);
   end Locate;

   procedure Get_Entry
     (V : in out Volume;
      D : in out Disk.Device;
      C : Unsigned_32;
      Value : out Unsigned_32;
      Stat : out Result)
   is
      N : Block_Number;
      Offset : Natural;
   begin
      Value := 0;
      Locate (V, C, 0, N, Offset);
      Load (V, D, N, Stat);
      if Stat = Ok then
         Value := (if V.Format = FAT16
                   then Unsigned_32 (Get_16 (V.Cache, Offset))
                   else Get_32 (V.Cache, Offset) and 16#0FFF_FFFF#);
      end if;
   end Get_Entry;

   --  Set C's entry in every copy of the FAT, each written at once.
   --  FAT32 keeps the top four bits of an entry as they were.
   procedure Set_Entry
     (V : in out Volume;
      D : in out Disk.Device;
      C : Unsigned_32;
      Value : Unsigned_32;
      Stat : out Result)
   is
      N : Block_Number;
      Offset : Natural;
   begin
      Stat := Ok;
      for Copy in 0 .. V.FATs - 1 loop
         Locate (V, C, Copy, N, Offset);
         Load (V, D, N, Stat);
         exit when Stat /= Ok;
         if V.Format = FAT16 then
            Put_16 (V.Cache, Offset, Unsigned_16 (Value and 16#FFFF#));
         else
            Put_32 (V.Cache, Offset,
                    (Get_32 (V.Cache, Offset) and 16#F000_0000#)
                    or (Value and 16#0FFF_FFFF#));
         end if;
         Commit (V, D, Stat);
         exit when Stat /= Ok;
      end loop;
   end Set_Entry;

   --  The next cluster after C, or 0 at the end of the chain
   procedure Next
     (V : in out Volume;
      D : in out Disk.Device;
      C : Unsigned_32;
      Into : out Unsigned_32;
      Stat : out Result)
   is
      Value : Unsigned_32;
   begin
      Get_Entry (V, D, C, Value, Stat);
      Into := (if Stat = Ok and then In_Range (V, Value) then Value
               else 0);
   end Next;

   --  Find a free cluster from the hint on and mark it the end of a
   --  chain: it belongs to nobody until it is linked
   procedure Allocate
     (V : in out Volume;
      D : in out Disk.Device;
      C : out Unsigned_32;
      Stat : out Result)
   is
      Try : Unsigned_32 := (if In_Range (V, V.Hint) then V.Hint
                              else 2);
      Value : Unsigned_32;
   begin
      C := 0;
      for Step in 1 .. V.Count loop
         Get_Entry (V, D, Try, Value, Stat);
         if Stat /= Ok then
            return;
         end if;
         if Value = 0 then
            Set_Entry (V, D, Try, End_Mark (V), Stat);
            if Stat = Ok then
               C := Try;
               V.Hint := (if Try = V.Count + 1 then 2 else Try + 1);
            end if;
            return;
         end if;
         Try := (if Try = V.Count + 1 then 2 else Try + 1);
      end loop;
      Stat := Full;
   end Allocate;

   ---------------------------------------------------------------
   --  Mounting
   ---------------------------------------------------------------

   function Signed (B : Block) return Boolean is
     (B (510) = 16#55# and then B (511) = 16#AA#);

   function Boot_Sector (B : Block) return Boolean is
     ((B (0) = 16#EB# or else B (0) = 16#E9#)
      and then Get_16 (B, 11) = Block_Size
      and then B (13) in 1 | 2 | 4 | 8 | 16 | 32 | 64 | 128
      and then Get_16 (B, 14) > 0
      and then B (16) in 1 .. 2);

   procedure Mount
     (V : in out Volume; D : in out Disk.Device; Stat : out Result)
   is
      Root_Entries : Unsigned_32;
      Total : Unsigned_32;
      Data_Blocks : Unsigned_32;
      Info : Unsigned_32;
   begin
      V.Mounted := False;
      V.Valid := False;
      V.Dirty := False;
      V.Start := 0;
      Load (V, D, 0, Stat);
      if Stat /= Ok then
         return;
      end if;
      if not Signed (V.Cache) then
         Stat := Unsupported;
         return;
      end if;
      --  No boot sector in block 0: a master boot record, whose first
      --  partition entry, at 446, has its first block at 8
      if not Boot_Sector (V.Cache) then
         if V.Cache (446 + 4) = 0 then
            Stat := Unsupported;
            return;
         end if;
         V.Start := Get_32 (V.Cache, 446 + 8);
         Load (V, D, V.Start, Stat);
         if Stat /= Ok then
            return;
         end if;
         if not Signed (V.Cache) or else not Boot_Sector (V.Cache) then
            Stat := Unsupported;
            return;
         end if;
      end if;

      --  The BIOS parameter block (FAT specification, 3.1 to 3.3)
      V.Per_Cluster := Positive (V.Cache (13));
      V.Reserved := Unsigned_32 (Get_16 (V.Cache, 14));
      V.FATs := Unsigned_32 (V.Cache (16));
      Root_Entries := Unsigned_32 (Get_16 (V.Cache, 17));
      Total := Unsigned_32 (Get_16 (V.Cache, 19));
      if Total = 0 then
         Total := Get_32 (V.Cache, 32);
      end if;
      V.FAT_Blocks := Unsigned_32 (Get_16 (V.Cache, 22));
      if V.FAT_Blocks = 0 then
         V.FAT_Blocks := Get_32 (V.Cache, 36);
      end if;
      V.Root_Blocks := (Root_Entries * Entry_Size + Block_Size - 1)
        / Block_Size;
      V.Root_Block := V.Reserved + V.FATs * V.FAT_Blocks;
      V.Data_Block := V.Root_Block + V.Root_Blocks;
      if V.FAT_Blocks = 0 or else Total <= V.Data_Block then
         Stat := Corrupt;
         return;
      end if;
      Data_Blocks := Total - V.Data_Block;
      V.Count := Data_Blocks / Unsigned_32 (V.Per_Cluster);

      --  The cluster count alone decides the type (3.5)
      if V.Count < 4_085 then
         Stat := Unsupported;  --  FAT12
         return;
      elsif V.Count < 65_525 then
         V.Format := FAT16;
      else
         V.Format := FAT32;
         V.Root_First := Get_32 (V.Cache, 44);
         Info := Unsigned_32 (Get_16 (V.Cache, 48));
         if not In_Range (V, V.Root_First) then
            Stat := Corrupt;
            return;
         end if;
         --  FSInfo's free count would go stale as we allocate:
         --  mark it unknown once, as the specification allows (5)
         if Info in 1 .. V.Reserved - 1 then
            Load (V, D, V.Start + Info, Stat);
            if Stat /= Ok then
               return;
            end if;
            if Get_32 (V.Cache, 0) = 16#4161_5252#
              and then Get_32 (V.Cache, 484) = 16#6141_7272#
            then
               if In_Range (V, Get_32 (V.Cache, 492)) then
                  V.Hint := Get_32 (V.Cache, 492);
               end if;
               if Get_32 (V.Cache, 488) /= 16#FFFF_FFFF# then
                  Put_32 (V.Cache, 488, 16#FFFF_FFFF#);
                  Commit (V, D, Stat);
                  if Stat /= Ok then
                     return;
                  end if;
               end if;
            end if;
         end if;
      end if;
      V.Mounted := True;
      Stat := Ok;
   end Mount;

   procedure Count_Free
     (V : in out Volume;
      D : in out Disk.Device;
      Free : out Unsigned_32;
      Stat : out Result)
   is
      Value : Unsigned_32;
   begin
      Free := 0;
      Stat := Ok;
      for C in 2 .. V.Count + 1 loop
         Get_Entry (V, D, C, Value, Stat);
         exit when Stat /= Ok;
         if Value = 0 then
            Free := Free + 1;
         end if;
      end loop;
   end Count_Free;

   ---------------------------------------------------------------
   --  The root directory, a block at a time
   ---------------------------------------------------------------

   type Cursor is record
      N : Block_Number := 0;  --  the block, absolute
      Index : Unsigned_32 := 0;  --  FAT16: block in the root
      Cluster : Unsigned_32 := 0;  --  FAT32: cluster, block in it
      Within : Natural := 0;
      Done : Boolean := False;
   end record;

   function Start_Root (V : Volume) return Cursor is
     (if V.Format = FAT16
      then (N => V.Start + V.Root_Block, Index => 0, others => <>)
      else (N => First_Block (V, V.Root_First),
            Cluster => V.Root_First, others => <>));

   procedure Step
     (V : in out Volume;
      D : in out Disk.Device;
      Cur : in out Cursor;
      Stat : out Result)
   is
      C : Unsigned_32;
   begin
      Stat := Ok;
      if V.Format = FAT16 then
         Cur.Index := Cur.Index + 1;
         Cur.Done := Cur.Index >= V.Root_Blocks;
         Cur.N := Cur.N + 1;
      elsif Cur.Within + 1 < V.Per_Cluster then
         Cur.Within := Cur.Within + 1;
         Cur.N := Cur.N + 1;
      else
         Next (V, D, Cur.Cluster, C, Stat);
         if C = 0 then
            Cur.Done := True;
         else
            Cur.Cluster := C;
            Cur.Within := 0;
            Cur.N := First_Block (V, C);
         end if;
      end if;
   end Step;

   function Name_At (B : Block; E : Natural) return Short_Name is
     (B (E .. E + 10));

   function Is_Listed (B : Block; E : Natural) return Boolean is
     (B (E) /= 0 and then B (E) /= Free_Mark
      and then B (E + 11) /= Attr_Long
      and then (B (E + 11) and Attr_Volume) = 0);

   --  Look for Name; on the way, note the first free entry
   procedure Find
     (V : in out Volume;
      D : in out Disk.Device;
      Name : Short_Name;
      Found : out Boolean;
      Where : out Block_Number;
      Index : out Natural;
      Has_Free : out Boolean;
      Free_N : out Block_Number;
      Free_I : out Natural;
      Last : out Unsigned_32;
      Stat : out Result)
   is
      Cur : Cursor := Start_Root (V);
   begin
      Found := False;
      Has_Free := False;
      Where := 0;
      Index := 0;
      Free_N := 0;
      Free_I := 0;
      Last := Cur.Cluster;
      loop
         Load (V, D, Cur.N, Stat);
         if Stat /= Ok then
            return;
         end if;
         Last := Cur.Cluster;
         for I in 0 .. Per_Block - 1 loop
            declare
               E : constant Natural := I * Entry_Size;
            begin
               if V.Cache (E) = 0 or else V.Cache (E) = Free_Mark then
                  if not Has_Free then
                     Has_Free := True;
                     Free_N := Cur.N;
                     Free_I := I;
                  end if;
                  --  0: this entry and every one after it are free
                  if V.Cache (E) = 0 then
                     return;
                  end if;
               elsif Is_Listed (V.Cache, E)
                 and then Name_At (V.Cache, E) = Name
               then
                  Found := True;
                  Where := Cur.N;
                  Index := I;
                  return;
               end if;
            end;
         end loop;
         Step (V, D, Cur, Stat);
         if Stat /= Ok or else Cur.Done then
            return;
         end if;
      end loop;
   end Find;

   --  FAT32's root is full: give it another cluster, all zeros
   procedure Grow_Root
     (V : in out Volume;
      D : in out Disk.Device;
      Last : Unsigned_32;
      N : out Block_Number;
      Stat : out Result)
   is
      C : Unsigned_32;
   begin
      N := 0;
      if V.Format = FAT16 then
         Stat := Full;
         return;
      end if;
      Allocate (V, D, C, Stat);
      if Stat /= Ok then
         return;
      end if;
      for B in 0 .. V.Per_Cluster - 1 loop
         Fresh (V, D, First_Block (V, C) + Unsigned_32 (B), Stat);
         if Stat = Ok then
            Commit (V, D, Stat);
         end if;
         if Stat /= Ok then
            return;
         end if;
      end loop;
      Set_Entry (V, D, Last, C, Stat);
      N := First_Block (V, C);
   end Grow_Root;

   ---------------------------------------------------------------
   --  Names
   ---------------------------------------------------------------

   function Allowed (C : Character) return Boolean is
     (C in 'A' .. 'Z' | '0' .. '9' | '_' | '-' | '~' | '!' | '#'
         | '$' | '%' | '&' | '(' | ')' | '@' | '^' | '{' | '}');

   procedure To_Short (Name : String; S : out Short_Name;
                       Valid : out Boolean)
   is
      Dot : Natural := 0;
      Into : Natural := 0;
   begin
      S := [others => Character'Pos (' ')];
      Valid := False;
      for I in Name'Range loop
         if Name (I) = '.' then
            if Dot /= 0 then
               return;
            end if;
            Dot := I;
         end if;
      end loop;
      declare
         Base_Last : constant Natural :=
           (if Dot = 0 then Name'Last else Dot - 1);
      begin
         if Base_Last < Name'First or else Base_Last - Name'First > 7
           or else (Dot /= 0 and then Name'Last - Dot > 3)
         then
            return;
         end if;
         for I in Name'First .. Name'Last loop
            if I /= Dot then
               declare
                  C : constant Character :=
                    (if Name (I) in 'a' .. 'z'
                     then Character'Val (Character'Pos (Name (I)) - 32)
                     else Name (I));
               begin
                  if not Allowed (C) then
                     return;
                  end if;
                  Into := (if I < Dot or else Dot = 0
                           then I - Name'First
                           else 8 + I - Dot - 1);
                  S (Into) := Character'Pos (C);
               end;
            end if;
         end loop;
      end;
      Valid := True;
   end To_Short;

   function From_Short (S : Short_Name) return String is
      Base : String (1 .. 8);
      Ext : String (1 .. 3);
      BL : Natural := 0;
      EL : Natural := 0;
   begin
      for I in 0 .. 7 loop
         if S (I) /= Character'Pos (' ') then
            BL := I + 1;
         end if;
         Base (I + 1) := Character'Val (S (I));
      end loop;
      for I in 0 .. 2 loop
         if S (8 + I) /= Character'Pos (' ') then
            EL := I + 1;
         end if;
         Ext (I + 1) := Character'Val (S (8 + I));
      end loop;
      return Base (1 .. BL)
        & (if EL = 0 then "" else "." & Ext (1 .. EL));
   end From_Short;

   ---------------------------------------------------------------
   --  Files
   ---------------------------------------------------------------

   procedure Open
     (V : in out Volume;
      D : in out Disk.Device;
      F : in out File;
      Name : String;
      How : Mode;
      Stat : out Result)
   is
      S : Short_Name;
      Valid : Boolean;
      Found : Boolean;
      Where : Block_Number;
      Index : Natural;
      Has_Free : Boolean;
      Free_N : Block_Number;
      Free_I : Natural;
      Last : Unsigned_32;
      Stamp : constant Unsigned_32 := Now;
      E : Natural;
   begin
      To_Short (Name, S, Valid);
      if not Valid then
         Stat := Bad_Name;
         return;
      end if;
      Find (V, D, S, Found, Where, Index, Has_Free, Free_N, Free_I,
            Last, Stat);
      if Stat /= Ok then
         return;
      end if;
      if not Found then
         if How = Read then
            Stat := Not_Found;
            return;
         end if;
         if not Has_Free then
            Grow_Root (V, D, Last, Free_N, Stat);
            if Stat /= Ok then
               return;
            end if;
            Free_I := 0;
         end if;
         --  A new entry: no cluster yet, size 0
         Load (V, D, Free_N, Stat);
         if Stat /= Ok then
            return;
         end if;
         E := Free_I * Entry_Size;
         V.Cache (E .. E + Entry_Size - 1) := [others => 0];
         V.Cache (E .. E + 10) := S;
         V.Cache (E + 11) := Attr_File;
         Put_16 (V.Cache, E + 14, Unsigned_16 (Stamp and 16#FFFF#));
         Put_16
           (V.Cache, E + 16, Unsigned_16 (Shift_Right (Stamp, 16)));
         Put_16
           (V.Cache, E + 18, Unsigned_16 (Shift_Right (Stamp, 16)));
         Put_16 (V.Cache, E + 22, Unsigned_16 (Stamp and 16#FFFF#));
         Put_16
           (V.Cache, E + 24, Unsigned_16 (Shift_Right (Stamp, 16)));
         Commit (V, D, Stat);
         if Stat /= Ok then
            return;
         end if;
         Where := Free_N;
         Index := Free_I;
      end if;

      Load (V, D, Where, Stat);
      if Stat /= Ok then
         return;
      end if;
      E := Index * Entry_Size;
      if (V.Cache (E + 11) and Attr_Dir) /= 0 then
         Stat := Bad_Name;
         return;
      end if;
      F.Entry_B := Where;
      F.Entry_I := Index;
      F.How := How;
      F.First := Unsigned_32 (Get_16 (V.Cache, E + 26));
      if V.Format = FAT32 then
         F.First := F.First
           or Shift_Left (Unsigned_32 (Get_16 (V.Cache, E + 20)), 16);
      end if;
      F.Length := Get_32 (V.Cache, E + 28);
      F.Pos := 0;
      F.Current := F.First;
      if F.First /= 0 and then not In_Range (V, F.First) then
         Stat := Corrupt;
         return;
      end if;

      --  To append, find the cluster that holds the last byte
      if How = Append and then F.Length > 0 then
         if F.First = 0 then
            Stat := Corrupt;
            return;
         end if;
         for K in 1 .. (F.Length - 1) / Unsigned_32 (Cluster_Bytes (V))
         loop
            Next (V, D, F.Current, F.Current, Stat);
            if Stat /= Ok then
               return;
            end if;
            if F.Current = 0 then
               Stat := Corrupt;
               return;
            end if;
         end loop;
      end if;
      F.Open := True;
      Stat := Ok;
   end Open;

   procedure Write
     (V : in out Volume;
      D : in out Disk.Device;
      F : in out File;
      Data : Byte_Array;
      Stat : out Result)
   is
      CB : constant Unsigned_32 := Unsigned_32 (Cluster_Bytes (V));
      I : Natural := Data'First;
      C : Unsigned_32;
   begin
      Stat := Ok;
      if F.How /= Append then
         Stat := Bad_Name;
         return;
      end if;
      while I <= Data'Last loop
         if F.Length > 16#FFFF_FFFF# - Block_Size then
            Stat := Full;
            return;
         end if;
         if F.First = 0 then
            Allocate (V, D, C, Stat);
            exit when Stat /= Ok;
            F.First := C;
            F.Current := C;
         elsif F.Length mod CB = 0 and then F.Length > 0 then
            --  The cluster is full. Its data goes out before the FAT
            --  points on from it. A chain left longer than the size
            --  by a power cut already has the next cluster: reuse it.
            Flush (V, D, Stat);
            exit when Stat /= Ok;
            Next (V, D, F.Current, C, Stat);
            exit when Stat /= Ok;
            if C = 0 then
               Allocate (V, D, C, Stat);
               exit when Stat /= Ok;
            end if;
            --  Linking again what was linked writes both copies of
            --  the FAT, in case the cut came between them
            Set_Entry (V, D, F.Current, C, Stat);
            exit when Stat /= Ok;
            F.Current := C;
         end if;
         declare
            In_Cluster : constant Unsigned_32 := F.Length mod CB;
            N : constant Block_Number :=
              First_Block (V, F.Current) + In_Cluster / Block_Size;
            Off : constant Natural := Natural (F.Length mod Block_Size);
            Run : constant Natural :=
              Natural'Min (Block_Size - Off, Data'Last - I + 1);
         begin
            if Off = 0 then
               Fresh (V, D, N, Stat);
            else
               Load (V, D, N, Stat);
            end if;
            exit when Stat /= Ok;
            V.Cache (Off .. Off + Run - 1) := Data (I .. I + Run - 1);
            V.Dirty := True;
            F.Length := F.Length + Unsigned_32 (Run);
            I := I + Run;
         end;
      end loop;
   end Write;

   procedure Sync
     (V : in out Volume;
      D : in out Disk.Device;
      F : in out File;
      Stat : out Result)
   is
      E : constant Natural := F.Entry_I * Entry_Size;
      Stamp : constant Unsigned_32 := Now;
   begin
      Flush (V, D, Stat);
      if Stat /= Ok or else F.How /= Append then
         return;
      end if;
      Load (V, D, F.Entry_B, Stat);
      if Stat /= Ok then
         return;
      end if;
      Put_16 (V.Cache, E + 26, Unsigned_16 (F.First and 16#FFFF#));
      if V.Format = FAT32 then
         Put_16
           (V.Cache, E + 20, Unsigned_16 (Shift_Right (F.First, 16)));
      end if;
      Put_32 (V.Cache, E + 28, F.Length);
      Put_16 (V.Cache, E + 22, Unsigned_16 (Stamp and 16#FFFF#));
      Put_16 (V.Cache, E + 24, Unsigned_16 (Shift_Right (Stamp, 16)));
      Put_16 (V.Cache, E + 18, Unsigned_16 (Shift_Right (Stamp, 16)));
      V.Cache (E + 11) := V.Cache (E + 11) or Attr_File;
      Commit (V, D, Stat);
   end Sync;

   procedure Read
     (V : in out Volume;
      D : in out Disk.Device;
      F : in out File;
      Data : out Byte_Array;
      Last : out Integer;
      Stat : out Result)
   is
      CB : constant Unsigned_32 := Unsigned_32 (Cluster_Bytes (V));
      I : Natural := Data'First;
   begin
      Data := [others => 0];
      Stat := Ok;
      while I <= Data'Last and then F.Pos < F.Length loop
         if F.Pos mod CB = 0 and then F.Pos > 0 then
            Next (V, D, F.Current, F.Current, Stat);
            exit when Stat /= Ok;
            if F.Current = 0 then
               Stat := Corrupt;
               exit;
            end if;
         end if;
         declare
            N : constant Block_Number :=
              First_Block (V, F.Current) + (F.Pos mod CB) / Block_Size;
            Off : constant Natural := Natural (F.Pos mod Block_Size);
            Run : constant Natural :=
              Natural (Unsigned_32'Min
                (Unsigned_32'Min (Unsigned_32 (Block_Size - Off),
                                  F.Length - F.Pos),
                 Unsigned_32 (Data'Last - I + 1)));
         begin
            Load (V, D, N, Stat);
            exit when Stat /= Ok;
            Data (I .. I + Run - 1) := V.Cache (Off .. Off + Run - 1);
            F.Pos := F.Pos + Unsigned_32 (Run);
            I := I + Run;
         end;
      end loop;
      Last := I - 1;
   end Read;

   procedure Close
     (V : in out Volume;
      D : in out Disk.Device;
      F : in out File;
      Stat : out Result) is
   begin
      Sync (V, D, F, Stat);
      F.Open := False;
   end Close;

   procedure List
     (V : in out Volume; D : in out Disk.Device; Stat : out Result)
   is
      Cur : Cursor := Start_Root (V);
   begin
      loop
         Load (V, D, Cur.N, Stat);
         if Stat /= Ok then
            return;
         end if;
         for I in 0 .. Per_Block - 1 loop
            declare
               E : constant Natural := I * Entry_Size;
            begin
               if V.Cache (E) = 0 then
                  return;
               end if;
               if Is_Listed (V.Cache, E)
                 and then (V.Cache (E + 11) and Attr_Dir) = 0
               then
                  declare
                     Name : constant String :=
                       From_Short (Name_At (V.Cache, E));
                     Bytes : constant Unsigned_32 :=
                       Get_32 (V.Cache, E + 28);
                  begin
                     --  Visit may read files: the cache is then
                     --  someone else's, so load the block again
                     Visit (Name, Bytes);
                     Load (V, D, Cur.N, Stat);
                     if Stat /= Ok then
                        return;
                     end if;
                  end;
               end if;
            end;
         end loop;
         Step (V, D, Cur, Stat);
         if Stat /= Ok or else Cur.Done then
            return;
         end if;
      end loop;
   end List;
end Keel.FS.FAT;
