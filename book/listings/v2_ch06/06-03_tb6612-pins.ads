type Mode is
  (Clockwise, Counter_Clockwise, Short_Brake, Stop, Standby);

type Pins is record
   IN1, IN2, PWM, STBY : Level;
end record;

--  OUT1 high is clockwise; Stop leaves both outputs off (high
--  impedance), so the motor coasts
function Pins_For (M : Mode) return Pins is
  (case M is
     when Clockwise => (High, Low, High, High),
     when Counter_Clockwise => (Low, High, High, High),
     when Short_Brake => (High, High, High, High),
     when Stop => (Low, Low, High, High),
     when Standby => (Low, Low, Low, Low));
