--  SPDX-License-Identifier: Apache-2.0
--  Hold a DC motor at a set speed: a TB6612FNG H-bridge drives it
--  (PWMA GP2, AIN1 GP3, AIN2 GP4, STBY GP5), its encoder counts on
--  GP14/GP15, and a fixed-point PID runs at 100 Hz. Speed is in
--  encoder counts per 10 ms period. Tune the gains for your motor.
with Keel;                     use type Keel.Status;
with Keel.Clock.RP2350;        use Keel.Clock.RP2350;
with Keel.Control;             use Keel.Control;
with Keel.Control.PID;         use Keel.Control.PID;
with Keel.Drivers.TB6612;      use Keel.Drivers.TB6612;
with Keel.Drivers.TB6612.Bridge;
with Keel.Encoder;             use Keel.Encoder;
with Keel.Encoder.RP2350;
with Keel.GPIO;                use Keel.GPIO;
with Keel.GPIO.RP2350;         use Keel.GPIO.RP2350;
with Keel.PIO.RP2350;
with Keel.PWM;
with Keel.PWM.RP2350;
with Keel.Time;                use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.Units;               use Keel.Units;

procedure Motor_PID is
   package PWM renames Keel.PWM.RP2350;

   Full : constant := 1_000;   --  the bridge's commands: -1000 .. 1000

   Drive  : PWM.Output (2);
   IN1    : Output_Pin (3);
   IN2    : Output_Pin (4);
   STBY   : Output_Pin (5);
   Shaft  : Keel.Encoder.RP2350.Counter (B => 0, M => 0, A => 14);
   Speed_PWM : Keel.PWM.Setting;

   procedure Set_IN1 (To : Level) is begin Set (IN1, To); end Set_IN1;
   procedure Set_IN2 (To : Level) is begin Set (IN2, To); end Set_IN2;
   procedure Set_STBY (To : Level) is begin Set (STBY, To); end Set_STBY;
   procedure Set_PWM (Duty : Natural) is
   begin
      PWM.Set_Level
        (Drive, (Keel.PWM.Top (Speed_PWM) + 1) * Duty / Full);
   end Set_PWM;

   --  At most 50 counts of change a period: a soft start
   package Motor is new Keel.Drivers.TB6612.Bridge
     (Set_IN1, Set_IN2, Set_STBY, Set_PWM, Full => Full, Max_Step => 50);

   G      : constant Gains := (Kp => 2 * Unity, Ki => Unity / 4, Kd => 0);
   Target : constant Signal := 20;   --  counts per period
   Loop_C : Keel.Control.PID.Controller;
   Out_W  : Wide;
   Old    : Count;
   Now    : Count;
   Done   : Boolean;
   Stat   : Keel.Status;
   Next   : Time;
   Ticks  : Natural := 0;

   procedure Check (What : String) is
   begin
      if Stat /= Keel.Ok then
         Keel.Trace.Put_Line (What & ": " & Stat'Image);
         loop
            null;
         end loop;
      end if;
   end Check;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Stat);
   Keel.Time.Bare.Start (Crystal);
   Keel.GPIO.RP2350.Enable;
   Keel.PWM.RP2350.Enable;
   Keel.PIO.RP2350.Enable (0);

   Keel.PWM.Solve (PWM.Slice_Limits, Hertz (Sys_Frequency), "20 kHz",
                   Keel.PWM.Trailing_Edge, Speed_PWM, Stat);
   Check ("20 kHz");
   PWM.Claim (Drive, Speed_PWM, Stat);
   Check ("GP2");
   Claim (IN1, (others => <>), Stat);
   Check ("GP3");
   Claim (IN2, (others => <>), Stat);
   Check ("GP4");
   Claim (STBY, (others => <>), Stat);
   Check ("GP5");
   Keel.Encoder.RP2350.Open (Shaft, Stat);
   Check ("encoder");

   Motor.Initialize;   --  standby, disarmed
   Motor.Arm (0, Done);
   Keel.Encoder.RP2350.Read (Shaft, Old, Stat);
   Loop_C := Start (Measured => 0);

   Next := Keel.Time.Bare.Clock;
   loop
      Next := Next + Milliseconds (10);
      Keel.Time.Bare.Wait_Until (Next);
      Keel.Encoder.RP2350.Read (Shaft, Now, Stat);
      declare
         Moved_Now : constant Signal :=
           Signal (Long_Long_Integer'Max (-2**20, Long_Long_Integer'Min
                     (2**20, Moved (Old, Now))));
      begin
         Old := Now;
         Step (Loop_C, G, Set => Target, Now => Moved_Now, Max => Full,
               Output => Out_W);
         Motor.Drive (Command (Out_W));
         Ticks := Ticks + 1;
         if Ticks mod 50 = 0 then
            Keel.Trace.Put_Line ("speed" & Moved_Now'Image & ", drive"
                                 & Motor.Applied'Image);
         end if;
      end;
   end loop;
end Motor_PID;
