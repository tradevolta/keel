IN1 : Output_Pin (3);
IN2 : Output_Pin (6);
STBY : Output_Pin (7);
Tracer : Output_Pin (22);
Speed : PWM.Output (2);
Wheel : Keel.Encoder.RP2350.Counter (B => 0, M => 0, A => 20);

--  150 MHz / 20 kHz: 7500 counts, levels 0 to 7500
Full_Level : constant := 7_500;

procedure Set_IN1 (To : Level) is
begin
   Set (IN1, To);
end Set_IN1;

procedure Set_IN2 (To : Level) is
begin
   Set (IN2, To);
end Set_IN2;

procedure Set_STBY (To : Level) is
begin
   Set (STBY, To);
end Set_STBY;

procedure Set_PWM (Duty : Natural) is
begin
   PWM.Set_Level (Speed, Count (Duty));
end Set_PWM;

--  A tenth of full a period: 0 to full in 10 ms
package Bridge is new Keel.Drivers.TB6612.Bridge
  (Set_IN1, Set_IN2, Set_STBY, Set_PWM,
   Full => Full_Level, Max_Step => Full_Level / 10);

function Full return Full_Scale is (Full_Level);
