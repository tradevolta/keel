--  In the HardFault handler: keep the dump, then start again.
--  Board.Reboot would first wait for the console to drain, and in
--  a fault handler the UART's interrupt never comes.
procedure Keep (D : Dump) is
   R : Keel.FS.Result;
begin
   Log.Save (D, R);
   Chip_Reset.Now;
end Keep;
