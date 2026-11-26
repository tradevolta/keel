procedure Send (Bus : in out Controller; F : Frame; Stat : out Status)
is
   Q : constant FDCAN_TXFQS_Register := R.FDCAN_TXFQS;
begin
   if Status_Register.BO = B_0x1 then
      Stat := Off_Bus;
   elsif Q.TFQF = B_0x1 then
      Stat := Full;
   else
      declare
         Put  : constant Natural := Natural (Q.TFQPI);
         Base : constant Natural := Tx_Word + Element_Words * Put;
         E    : constant Elements.Element := Elements.To_Tx (F);
      begin
         for I in E'Range loop
            RAM (Base + I) := E (I);
         end loop;
         TXBAR := Shift_Left (1, Put);
         Bump (Sent_N);
         Stat := Ok;
      end;
   end if;
end Send;
