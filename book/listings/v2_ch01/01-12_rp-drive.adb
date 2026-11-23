--  Open drain from a push-pull pin: the output level stays low,
--  and enabling the output pulls the line low (12.2.13)
procedure Drive (Pin : Pin_Id; Low : Boolean) is
begin
   if Low then
      RP2350_SVD.SIO_Pins.Enable_Output (Set_Of (Pin));
   else
      RP2350_SVD.SIO_Pins.Disable_Output (Set_Of (Pin));
   end if;
end Drive;
