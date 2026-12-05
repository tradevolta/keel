--  Into standby, STBY goes low first; out of it, last, once
--  IN1, IN2 and PWM say what to do. The chip's own dead time
--  covers the change between modes (datasheet, "H-SW Operating
--  Description").
procedure Apply (M : Mode; Duty : Natural) is
   P : constant Pins := Pins_For (M);
begin
   if M = Standby then
      Set_STBY (Low);
   end if;
   Set_PWM (Duty);
   Set_IN1 (P.IN1);
   Set_IN2 (P.IN2);
   Set_STBY (P.STBY);
   Now := M;
end Apply;
