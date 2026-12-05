--  SPDX-License-Identifier: Apache-2.0
--  The motor on the Pico 2 W. TB6612 channel A: PWMA on GP2 (pin
--  4), slice 1's A output at 20 kHz; AIN1 on GP3 (pin 5); AIN2 on
--  GP6 (pin 9); STBY on GP7 (pin 10). The encoder's A on GP20 (pin
--  26) and B on GP21 (pin 27), counted by PIO0's machine 0 with the
--  pins' pull-ups. The probe for the analyzer on GP22 (pin 29).
with Keel.Clock.RP2350; use Keel.Clock.RP2350;
with Keel.Cortex_M; use Keel.Cortex_M;
with Keel.Drivers.TB6612.Bridge;
with Keel.Encoder.RP2350;
with Keel.GPIO; use Keel.GPIO;
with Keel.GPIO.RP2350; use Keel.GPIO.RP2350;
with Keel.PIO.RP2350;
with Keel.PWM; use Keel.PWM;
with Keel.PWM.RP2350;
with Keel.Units; use Keel.Units;

package body Motor_IO is
   use Keel.Drivers.TB6612;
   use type Keel.Status;
   package PWM renames Keel.PWM.RP2350;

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

   procedure Initialize (Stat : out Keel.Status) is
      S : Setting;
   begin
      --  STBY first, and low: the bridge stays off while the rest
      --  is set up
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
         Solve (PWM.Slice_Limits, Hertz (Sys_Frequency), "20 kHz",
                Trailing_Edge, S, Stat);
      end if;
      --  Full_Level is the bridge's 100 %: the clock must be 150 MHz
      if Stat = Keel.Ok and then Top (S) + 1 /= Full_Level then
         Stat := Keel.Not_Supported;
      end if;
      if Stat = Keel.Ok then
         PWM.Claim (Speed, S, Stat);
      end if;
      if Stat = Keel.Ok then
         Keel.PIO.RP2350.Enable (0);
         Keel.Encoder.RP2350.Open (Wheel, Stat);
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

   procedure Read_Count
     (Value : out Keel.Encoder.Count; Stat : out Keel.Status) is
   begin
      Keel.Encoder.RP2350.Read (Wheel, Value, Stat);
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
     ("PWM GP2 20 kHz, AIN GP3/GP6, STBY GP7, encoder PIO0 GP20/21");
end Motor_IO;
