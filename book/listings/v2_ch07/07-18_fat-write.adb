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
