function Encode (D : Keel.Crash.Dump; Sequence : Unsigned_32)
  return Slot
is
   S : Slot := [others => 0];
begin
   Put (S, 0, Magic);
   Put (S, 1, Sequence);
   Put (S, 2, D.PC);
   Put (S, 3, D.LR);
   Put (S, 4, D.xPSR);
   Put (S, 5, D.Frame);
   Put (S, 6, D.CFSR);
   Put (S, 7, D.HFSR);
   Put (S, 8, D.MMFAR);
   Put (S, 9, D.BFAR);
   Put (S, 10, D.Breadcrumb);
   Put (S, 15, CRC.CRC32 (S (0 .. 59)));
   return S;
end Encode;
