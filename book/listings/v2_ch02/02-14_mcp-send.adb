procedure Send
  (C    : in out Chip;
   D    : in out Link.Device;
   F    : Frame;
   Stat : out Keel.Bus.CAN.Status)
is
   S     : Byte;
   Flags : Byte;
   Done  : Boolean;
begin
   Read_Register (D, EFLG, Flags, Done);
   if not Done then
      Stat := No_Controller;
      return;
   elsif (Flags and 16#20#) /= 0 then
      Stat := Off_Bus;
      return;
   end if;
   Read_Status (D, S, Done);
   if not Done then
      Stat := No_Controller;
      return;
   end if;
   --  READ STATUS: TXREQ of TXB0, TXB1 and TXB2 in bits 2, 4, 6
   for N in 0 .. 2 loop
      if (S and TXREQ_Bit (N)) = 0 then
         declare
            Image : constant Buffer_Bytes := TX_Image (F);
            Load  : Byte_Array (0 .. 13) := [others => 0];
            Go    : Byte_Array (0 .. 0) := [RTS_Code + RTS_Bit (N)];
         begin
            Load (0) := Byte (LOAD_TX_Code + 2 * N);
            Load (1 .. 13) := Image;
            Transfer (D, Load, Done);
            if Done then
               Transfer (D, Go, Done);
            end if;
            if Done and then C.Sent < Natural'Last then
               C.Sent := C.Sent + 1;
            end if;
            Stat := (if Done then Ok else No_Controller);
            return;
         end;
      end if;
   end loop;
   Stat := Full;
end Send;
