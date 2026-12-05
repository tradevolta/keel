--  SPDX-License-Identifier: Apache-2.0
--  The motor on the NUCLEO-G474RE. PWMA on PA6 (D12), TIM3's
--  channel 1 (AF2) at 20 kHz; AIN1 on PB5 (D4); AIN2 on PB4 (D5);
--  STBY on PB10 (D6). The encoder's A on PA0 (A0) and B on PA1
--  (A1), counted by TIM2 in encoder mode. The probe on PA9 (D8).
with Keel.Cortex_M; use Keel.Cortex_M;
with Keel.Drivers.TB6612.Bridge;
with Keel.Encoder.STM32G4;
with Keel.GPIO; use Keel.GPIO;
with Keel.GPIO.STM32G4; use Keel.GPIO.STM32G4;
with Keel.PWM; use Keel.PWM;
with Keel.PWM.STM32G4;
with Keel.Units; use Keel.Units;

package body Motor_IO is
   use Keel.Drivers.TB6612;
   use type Keel.Status;
   package PWM renames Keel.PWM.STM32G4;

   IN1 : Output_Pin (B, 5);
   IN2 : Output_Pin (B, 4);
   STBY : Output_Pin (B, 10);
   Tracer : Output_Pin (A, 9);
   Speed : PWM.Output (PWM.TIM3, 1, A, 6);
   Wheel : Keel.Encoder.STM32G4.Counter;

   --  The runtime's 170 MHz / 20 kHz: 8500 counts
   Timer_Clock : constant := 170_000_000;
   Full_Level : constant := 8_500;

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

   package Bridge is new Keel.Drivers.TB6612.Bridge
     (Set_IN1, Set_IN2, Set_STBY, Set_PWM,
      Full => Full_Level, Max_Step => Full_Level / 10);

   function Full return Full_Scale is (Full_Level);

   procedure Initialize (Stat : out Keel.Status) is
      S : Setting;
   begin
      Claim (STBY, (Initial => Low, others => <>), Stat);
      if Stat = Keel.Ok then
         Claim (IN1, (Initial => Low, others => <>), Stat);
      end if;
      if Stat = Keel.Ok then
         Claim (IN2, (Initial => Low, others => <>), Stat);
      end if;
      if Stat = Keel.Ok then
         Claim (Tracer, (Initial => Low, Slew => Fast), Stat);
      end if;
      if Stat = Keel.Ok then
         Solve (PWM.Timer_Limits, Hertz (Timer_Clock), "20 kHz",
                Trailing_Edge, S, Stat);
      end if;
      if Stat = Keel.Ok and then Top (S) + 1 /= Full_Level then
         Stat := Keel.Not_Supported;
      end if;
      if Stat = Keel.Ok then
         PWM.Claim (Speed, S, AF => 2, Stat => Stat);
      end if;
      if Stat = Keel.Ok then
         Keel.Encoder.STM32G4.Open (Wheel, Stat);
      end if;
      if Stat = Keel.Ok then
         Bridge.Initialize;
      end if;
   end Initialize;

   procedure Start_Cycle_Counter is
   begin
      DEMCR := (DEMCR with delta TRCENA => True);
      DWT_Ctrl := (DWT_Ctrl with delta CYCCNTENA => True);
   end Start_Cycle_Counter;

   function Cycles return Interfaces.Unsigned_32 is (DWT_CYCCNT);

   --  TIM2 counts by itself: there is nothing to wait for
   procedure Read_Count
     (Value : out Keel.Encoder.Count; Stat : out Keel.Status) is
   begin
      Value := Keel.Encoder.STM32G4.Read (Wheel);
      Stat := Keel.Ok;
   end Read_Count;

   procedure Arm (Want : Command; Done : out Boolean) is
   begin
      Bridge.Arm (Want, Done);
   end Arm;

   procedure Disarm is
   begin
      Bridge.Disarm;
   end Disarm;

   procedure Drive (Want : Command) is
   begin
      Bridge.Drive (Want);
   end Drive;

   function Is_Armed return Boolean is (Bridge.Is_Armed);
   function Applied return Command is (Bridge.Applied);

   procedure Probe (High : Boolean) is
   begin
      Set (Tracer, (if High then Keel.GPIO.High else Keel.GPIO.Low));
   end Probe;

   function Name return String is
     ("PWM PA6 20 kHz, AIN PB5/PB4, STBY PB10, encoder TIM2 PA0/PA1");
end Motor_IO;
