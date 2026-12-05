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
