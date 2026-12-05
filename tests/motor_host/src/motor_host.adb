--  SPDX-License-Identifier: Apache-2.0
--  Vol 2 Chapter 6 on the host. The bridge's table against the
--  datasheet's and its interlocks; the encoder's arithmetic; the
--  PIO program run instruction by instruction against the software
--  decoder; the project's own control job on a model motor (made
--  up, not measured); the supervisor's current rule; the task
--  set's response times; and the OLED's picture, as an SVG.
with Ada.Command_Line;
with Ada.Text_IO; use Ada.Text_IO;
with Interfaces; use Interfaces;
with Keel; use Keel;
with Keel.Control.PID;
with Keel.Drivers.TB6612; use Keel.Drivers.TB6612;
with Keel.Encoder;
with Keel.GPIO; use Keel.GPIO;
with Keel.PIO;
with Keel.Quadrature;
with Current_Limit;
with Model;
with Motor_Control; use Motor_Control;
with Motor_IO;
with Quad_Sim;
with Rig;
with Step_Plot;
with Timing;

procedure Motor_Host is
   use type Keel.Encoder.Count;
   use type Keel.PIO.Word;
   use type Keel.Control.Wide;
   use type Keel.Quadrature.Phase;
   use type Rig.Bridge_Pins;
   package PID renames Keel.Control.PID;

   Failures : Natural := 0;

   procedure Check (Name : String; OK : Boolean) is
   begin
      Put_Line ((if OK then "ok: " else "FAIL: ") & Name);
      if not OK then
         Failures := Failures + 1;
      end if;
   end Check;

   function Image (N : Long_Long_Integer) return String is
      S : constant String := N'Image;
   begin
      return (if N < 0 then S else S (S'First + 1 .. S'Last));
   end Image;

   function Image (N : Integer) return String is
     (Image (Long_Long_Integer (N)));

   --  A small deterministic generator, so a failure repeats
   Seed : Unsigned_64 := 16#2545_F491_4F6C_DD1D#;
   function Random (N : Positive) return Natural is
   begin
      Seed := Seed xor Shift_Left (Seed, 13);
      Seed := Seed xor Shift_Right (Seed, 7);
      Seed := Seed xor Shift_Left (Seed, 17);
      return Natural (Seed mod Unsigned_64 (N));
   end Random;

   Stat : Status;

   ------------------------------------------------------------------
   --  The bridge
   ------------------------------------------------------------------
   procedure Bridge_Tests is
      --  The datasheet's "H-SW Control Function" table, row by row:
      --  IN1, IN2, PWM, STBY and what OUT1 and OUT2 do
      type Row is record
         IN1, IN2, PWM, STBY : Level;
         M : Keel.Drivers.TB6612.Mode;
      end record;
      Table : constant array (1 .. 5) of Row :=
        [(High, High, High, High, Short_Brake),
         (Low, High, High, High, Counter_Clockwise),
         (High, Low, High, High, Clockwise),
         (Low, Low, High, High, Stop),
         (Low, Low, Low, Low, Standby)];
      Same : Boolean := True;
      Steps : Natural := 0;
      Done : Boolean;
   begin
      for R of Table loop
         Same := Same and then Pins_For (R.M) = (R.IN1, R.IN2, R.PWM, R.STBY);
      end loop;
      Check ("bridge: Pins_For matches the datasheet's five rows", Same);

      Motor_IO.Initialize (Stat);
      Motor_IO.Drive (7_500);
      Check ("bridge: disarmed, a drive does nothing (STBY low)",
             Rig.Pin_State.STBY = Low and then Rig.PWM_Level = 0
             and then Motor_IO.Applied = 0);
      Motor_IO.Arm (3_000, Done);
      Check ("bridge: arming with a command of 3000 is refused",
             not Done and then not Motor_IO.Is_Armed);
      Motor_IO.Arm (0, Done);
      Check ("bridge: arming at 0 works", Done and then Motor_IO.Is_Armed);
      while Motor_IO.Applied /= 7_500 and then Steps < 100 loop
         Motor_IO.Drive (7_500);
         Steps := Steps + 1;
      end loop;
      Check ("bridge: 0 to full takes " & Image (Steps)
             & " periods at 750 a period", Steps = 10);
      Check ("bridge: full clockwise is IN1 high, IN2 low, STBY high",
             Rig.Pin_State = (High, Low, High) and then Rig.PWM_Level = 7_500);
      Steps := 0;
      while Motor_IO.Applied /= -7_500 and then Steps < 100 loop
         Motor_IO.Drive (-7_500);
         Steps := Steps + 1;
         Same := Motor_IO.Applied = 0;
         if Same then
            Check ("bridge: a reversal passes through 0 (short brake)",
                   Rig.Pin_State.IN1 = High and then Rig.Pin_State.IN2 = High);
         end if;
      end loop;
      Check ("bridge: full to full reverse takes " & Image (Steps)
             & " periods", Steps = 20);
      Motor_IO.Disarm;
      Check ("bridge: disarm is standby at once",
             Rig.Pin_State.STBY = Low and then Rig.PWM_Level = 0
             and then not Motor_IO.Is_Armed);
   end Bridge_Tests;

   ------------------------------------------------------------------
   --  The encoder's arithmetic
   ------------------------------------------------------------------
   procedure Encoder_Tests is
      W : Keel.Encoder.Window := Keel.Encoder.Start (Window, 2**32 - 30);
      Over : Keel.Encoder.Movement;
      Now : Keel.Encoder.Count := 2**32 - 30;
      Worst : Long_Float := 0.0;
   begin
      Check ("encoder: 2**32 - 5 to 7 is +12",
             Keel.Encoder.Moved (2**32 - 5, 7) = 12);
      Check ("encoder: 7 to 2**32 - 5 is -12",
             Keel.Encoder.Moved (7, 2**32 - 5) = -12);
      for I in 1 .. 40 loop
         Now := Now + 3;
         Keel.Encoder.Push (W, Now, Over);
      end loop;
      Check ("encoder: across the wrap, 16 periods at 3 a period is 48",
             Over = 48);
      for M in Keel.Encoder.Window_Movement range -2_000 .. 2_000 loop
         declare
            Got : constant Long_Float := Long_Float
              (Keel.Encoder.Speed (M, Window * Period_Us, Output_Turn));
            Want : constant Long_Float :=
              Long_Float (M) / Model.Per_Turn / 0.016 * 600.0;
         begin
            Worst := Long_Float'Max (Worst, abs (Got - Want));
         end;
      end loop;
      Check ("encoder: Speed is within half a unit, -2000 to 2000",
             Worst <= 0.5);
      Put_Line ("   one count in 16 ms is "
                & Image (Long_Long_Integer (Keel.Encoder.Speed
                    (1, Window * Period_Us, Output_Turn)))
                & " tenths of rpm");
   end Encoder_Tests;

   ------------------------------------------------------------------
   --  The PIO program
   ------------------------------------------------------------------
   procedure PIO_Tests is
      M : Quad_Sim.Machine;
      Phase : Keel.Quadrature.Phase := 0;
      Want : Integer := 0;
      W : Keel.PIO.Word;
      Got : Boolean;
      Agrees : Boolean := True;
      Gap : Natural;

      function Signed (V : Keel.PIO.Word) return Integer is
        (Integer (Long_Long_Integer (0 - V) - (if 0 - V >= 2**31
                                                then 2**32 else 0)));

      --  The next phase forward (00 01 11 10) and back
      function Forward (P : Keel.Quadrature.Phase)
        return Keel.Quadrature.Phase
      is (case P is when 0 => 1, when 1 => 3, when 3 => 2, when 2 => 0);
      function Back (P : Keel.Quadrature.Phase)
        return Keel.Quadrature.Phase
      is (case P is when 0 => 2, when 2 => 3, when 3 => 1, when 1 => 0);

      --  Move to Next, hold it for Hold cycles
      procedure Go (Next : Keel.Quadrature.Phase; Hold : Natural) is
      begin
         Want := Want + Keel.Quadrature.Steps (Phase, Next);
         Phase := Next;
         Quad_Sim.Set_Pins (M, (Phase mod 2) = 1, Phase >= 2);
         Quad_Sim.Run (M, Hold);
      end Go;
   begin
      Quad_Sim.Start (M, False, False);
      Quad_Sim.Run (M, 50);
      --  A walk of 20 000 phases: mostly steps, some back, some
      --  invalid jumps; each phase held 13 to 60 cycles
      for I in 1 .. 20_000 loop
         declare
            R : constant Natural := Random (100);
            Next : constant Keel.Quadrature.Phase :=
              (if R < 60 then Forward (Phase)
               elsif R < 95 then Back (Phase)
               else 3 - Phase);
         begin
            Go (Next, 13 + Random (48));
         end;
         if I mod 1_000 = 0 then
            Quad_Sim.Read (M, W, Got);
            Agrees := Agrees and then Got and then Signed (W) = Want;
         end if;
      end loop;
      Check ("pio: after 20000 phases the count is " & Image (Want)
             & ", as Keel.Quadrature says", Agrees);
      --  Another 100 steps forward without a read: the FIFO fills
      --  in eight times round and then keeps those eight words
      for I in 1 .. 100 loop
         Go (Forward (Phase), 20);
      end loop;
      Check ("pio: unread, the FIFO's oldest word is "
             & Image (Signed (Quad_Sim.Oldest (M))) & ", not "
             & Image (Want), Signed (Quad_Sim.Oldest (M)) /= Want);
      Quad_Sim.Read (M, W, Got);
      Check ("pio: drained, the read is " & Image (Signed (W)),
             Got and then Signed (W) = Want);
      Gap := Quad_Sim.Longest_Gap (M);
      Check ("pio: the pins are read every " & Image (Gap)
             & " cycles at most", Gap <= 13);
      Put_Line ("   at 150 MHz, a phase of " & Image (Gap)
                & " cycles (" & Image (Gap * 1_000 / 150)
                & " ns) is seen: " & Image (150 / Gap)
                & " million counts/s");
      --  Too fast: phases of 4 cycles; the program misses some
      Quad_Sim.Start (M, False, False);
      Phase := 0;
      Want := 0;
      for I in 1 .. 1_000 loop
         Go (Forward (Phase), 4);
      end loop;
      Quad_Sim.Run (M, 50);
      Quad_Sim.Read (M, W, Got);
      Check ("pio: phases of 4 cycles are too fast: " & Image (Signed (W))
             & " counted of " & Image (Want), Signed (W) /= Want);
   end PIO_Tests;

   ------------------------------------------------------------------
   --  The control job on the model motor
   ------------------------------------------------------------------
   Full_Level : constant := 7_500;

   procedure Period is
   begin
      Rig.Encoder_Count := Model.Count;
      Control_Job;
      Model.Step (Long_Float (Motor_IO.Applied) / Long_Float (Full_Level),
                  0.001);
   end Period;

   procedure Begin_Run (G : PID.Gains := Default_Gains) is
   begin
      Model.Reset;
      Rig.Encoder_Works := True;
      Console_Orders.Set_Run (False);
      --  Let the speed window forget the last run
      for Ms in 1 .. Window + 4 loop
         Period;
      end loop;
      Guard.Clear;
      Guard.Set_Limit (Full_Level);
      Console_Orders.Set_Gains (G);
      Console_Orders.Set_Target (0);
      Console_Orders.Set_Run (True);
   end Begin_Run;

   type Metrics is record
      Rise, Settle : Natural := 0;
      Peak, Final : Long_Float := 0.0;
   end record;

   --  A step from 0 to Target at period 1, run for Length periods
   function Step_Response
     (Target : Deci_RPM; Length : Positive; G : PID.Gains := Default_Gains)
      return Metrics
   is
      R : Metrics;
      T : constant Long_Float := Long_Float (Target);
   begin
      Begin_Run (G);
      Console_Orders.Set_Target (Target);
      for Ms in 1 .. Length loop
         Period;
         R.Peak := Long_Float'Max (R.Peak, Model.Speed);
         if R.Rise = 0 and then Model.Speed >= 0.9 * T then
            R.Rise := Ms;
         end if;
         if abs (Model.Speed - T) > 0.02 * T then
            R.Settle := Ms;
         end if;
      end loop;
      R.Final := Model.Speed;
      return R;
   end Step_Response;

   --  How far Peak passed T, as "2.7 %"
   function Percent (Peak, T : Long_Float) return String is
      Tenths : constant Natural :=
        Natural (Long_Float'Max (0.0, (Peak - T) / T * 1000.0));
   begin
      return Image (Tenths / 10) & "." & Image (Tenths mod 10) & " %";
   end Percent;

   procedure Control_Tests is
      R : Metrics;
      Rows : constant array (1 .. 4) of PID.Gains :=
        [(4_096, 164, 0), (4_096, 1_311, 0), (32_768, 656, 0),
         (16_384, 656, 0)];
   begin
      R := Step_Response (2_000, 1_000);
      Check ("control: 0 to 200 rpm, 90 % in " & Image (R.Rise) & " ms",
             R.Rise in 1 .. 60);
      Check ("control: overshoot " & Percent (R.Peak, 2_000.0),
             R.Peak <= 2_000.0 * 1.05);
      Check ("control: within 2 % after " & Image (R.Settle) & " ms",
             R.Settle <= 150);
      Check ("control: after 1 s, " & Image (Integer (R.Final))
             & " tenths of rpm", abs (R.Final - 2_000.0) <= 10.0);
      Check ("control: the probe is low between jobs", not Rig.Probe_High);
      Check ("control: the recorder's newest sample is "
             & Image (Integer (Recorder.Latest.Speed)),
             Recorder.Latest.Target = 2_000
             and then abs (Recorder.Latest.Speed - 2_000) <= 10);

      Put_Line ("   gains in 1/4096: rise to 90 %, overshoot, settle to 2 %");
      for G of Rows loop
         R := Step_Response (2_000, 1_000, G);
         Put_Line ("   Kp " & Image (Integer (G.Kp)) & " Ki "
                   & Image (Integer (G.Ki)) & ": " & Image (R.Rise)
                   & " ms, " & Percent (R.Peak, 2_000.0) & ", "
                   & (if R.Settle >= 1_000 then "never"
                      else Image (R.Settle) & " ms"));
      end loop;
   end Control_Tests;

   --  Hold the shaft for a second at 200 rpm, let go: the PID with
   --  its clamp against a textbook one whose integral grows freely
   procedure Windup_Tests is
      Peak : Long_Float := 0.0;
      G : constant PID.Gains := Default_Gains;
      I : Long_Float := 0.0;
      U : Long_Float;
      Last : Keel.Encoder.Count;
      Win : Keel.Encoder.Window := Keel.Encoder.Start (Window, 0);
      Over : Keel.Encoder.Movement;
      S : Long_Float := 0.0;
      Naive_Peak : Long_Float := 0.0;
   begin
      Begin_Run;
      Console_Orders.Set_Target (2_000);
      Model.Hold (True);
      for Ms in 1 .. 200 loop
         Period;
      end loop;
      Guard.Clear;
      --  The stall detector would trip at 300 ms; keep it out of
      --  this test by letting go at 200 ms, then measure
      Model.Hold (False);
      for Ms in 1 .. 1_000 loop
         Period;
         Peak := Long_Float'Max (Peak, Model.Speed);
      end loop;

      Model.Reset;
      Model.Hold (True);
      Last := Model.Count;
      Win := Keel.Encoder.Start (Window, Last);
      for Ms in 1 .. 1_200 loop
         if Ms = 201 then
            Model.Hold (False);
         end if;
         Keel.Encoder.Push (Win, Model.Count, Over);
         S := Long_Float (Keel.Encoder.Speed
                            (Over, Window * Period_Us, Output_Turn));
         I := I + Long_Float (G.Ki) / 4_096.0 * (2_000.0 - S);
         U := Long_Float (G.Kp) / 4_096.0 * (2_000.0 - S) + I;
         U := Long_Float'Min (7_500.0, Long_Float'Max (-7_500.0, U));
         Model.Step (U / 7_500.0, 0.001);
         if Ms > 200 then
            Naive_Peak := Long_Float'Max (Naive_Peak, Model.Speed);
         end if;
      end loop;
      Check ("windup: after 200 ms held, the clamped PID overshoots "
             & Percent (Peak, 2_000.0),
             Peak <= 2_000.0 * 1.1);
      Check ("windup: a free integral overshoots "
             & Percent (Naive_Peak, 2_000.0),
             Naive_Peak > Peak + 200.0);
   end Windup_Tests;

   procedure Fault_Tests is
      S : Current_Limit.State := (Max => 7_500, others => <>);
      Downs : Natural := 0;
   begin
      Begin_Run;
      Console_Orders.Set_Target (2_000);
      Model.Hold (True);
      for Ms in 1 .. 400 loop
         Period;
      end loop;
      Check ("fault: held at half duty or more, stalled after 300 ms",
             Guard.Tripped = Stalled);
      Period;
      Check ("fault: and the bridge is in standby",
             not Motor_IO.Is_Armed and then Rig.Pin_State.STBY = Low);
      Model.Hold (False);

      Begin_Run;
      Console_Orders.Set_Target (1_000);
      for Ms in 1 .. 200 loop
         Period;
      end loop;
      Rig.Encoder_Works := False;
      for Ms in 1 .. 3 loop
         Period;
      end loop;
      Check ("fault: three reads without a count, no encoder",
             Guard.Tripped = No_Encoder);
      Period;
      Check ("fault: and the bridge is in standby", not Motor_IO.Is_Armed);

      for N in 1 .. 4 loop
         Current_Limit.Next (S, 600, 7_500, 400, 1_000);
         Downs := Downs + 1;
      end loop;
      Check ("limit: at 600 mA over 400, four readings take full to "
             & Image (S.Max), S.Max = 2_374 and then not S.Trip);
      for N in 1 .. 100 loop
         Current_Limit.Next (S, 300, 7_500, 400, 1_000);
      end loop;
      Check ("limit: under it, back to full in 1 s", S.Max = 7_500);
      Current_Limit.Next (S, 1_200, 7_500, 400, 1_000);
      Current_Limit.Next (S, 1_200, 7_500, 400, 1_000);
      Check ("limit: two readings at 1.2 A don't trip", not S.Trip);
      Current_Limit.Next (S, 1_200, 7_500, 400, 1_000);
      Check ("limit: the third trips, and the bound is 0",
             S.Trip and then S.Max = 0);
   end Fault_Tests;

   ------------------------------------------------------------------
   --  The task set
   ------------------------------------------------------------------
   procedure Timing_Tests is
      use Timing;
      --  Budgets in microseconds, to be measured on the board
      Doorbell : constant Job := ("doorbell  ", 5, 1_000, 1_000, 0);
      Control : constant Job := ("control   ", 60, 1_000, 1_000, 2);
      Alarm : constant Job := ("alarm     ", 5, 1_000, 1_000, 0);
      UART : constant Job := ("uart rx   ", 2, 87, 87, 0);
      I2C : constant Job := ("i2c       ", 4, 180, 180, 0);
      Supervisor : constant Job := ("supervisor", 4_000, 10_000, 10_000, 2);
      Console : constant Job := ("console   ", 2_000, 100_000,
                                    100_000, 2);
      Core_1 : constant Job_Set := [Doorbell, Control];
      Core_0 : constant Job_Set := [Alarm, UART, I2C, Supervisor, Console];
      One : constant Job_Set :=
        [Alarm, UART, I2C, Control, Supervisor, Console];
      Upside : constant Job_Set :=
        [Alarm, UART, I2C, Supervisor, Control, Console];

      procedure Show (Title : String; S : Job_Set) is
      begin
         Put_Line ("   " & Title & ", load " & Image (Load (S) / 10)
                   & "." & Image (Load (S) mod 10) & " %");
         for I in S'Range loop
            declare
               R : constant Natural := Response (S, I);
            begin
               Put_Line ("     " & S (I).Called & " R "
                         & (if R = 0 then "misses" else Image (R))
                         & " of " & Image (S (I).Deadline));
            end;
         end loop;
      end Show;
   begin
      Show ("core 1 (CPU 2)", Core_1);
      Show ("core 0 (CPU 1)", Core_0);
      Check ("timing: control's worst response on core 1 is "
             & Image (Response (Core_1, 2)) & " us",
             Response (Core_1, 2) in 1 .. 100);
      Check ("timing: every task on core 0 meets its deadline",
             (for all I in Core_0'Range => Response (Core_0, I) > 0));
      Show ("one core, rate monotonic", One);
      Check ("timing: one core, rate monotonic: all meet deadlines",
             (for all I in One'Range => Response (One, I) > 0));
      Show ("one core, supervisor above control", Upside);
      Check ("timing: supervisor above control: control misses",
             Response (Upside, 5) = 0);
      Put_Line ("   Liu and Layland for 6 tasks: "
                & Image (Bound (6) / 10) & "."
                & Image (Bound (6) mod 10) & " %");
   end Timing_Tests;

   ------------------------------------------------------------------
   --  The OLED's picture, from the recorder, as an SVG
   ------------------------------------------------------------------
   function SVG_Path return String is
     (if Ada.Command_Line.Argument_Count = 2
         and then Ada.Command_Line.Argument (1) = "--svg"
      then Ada.Command_Line.Argument (2) else "");

   --  The picture as an SVG, a rectangle for each run of lit pixels
   procedure Write_SVG (P : Step_Plot.Pages; Name : String) is
      F : File_Type;
      X : Natural;
   begin
      Create (F, Out_File, Name);
      Put_Line (F, "<?xml version=""1.0"" encoding=""UTF-8""?>");
      Put_Line (F, "<svg xmlns=""http://www.w3.org/2000/svg"" "
                & "viewBox=""0 0 128 64"" width=""512"" height=""256"" "
                & "shape-rendering=""crispEdges"" role=""img"" "
                & "aria-labelledby=""t d"">");
      Put_Line (F, "<title id=""t"">The OLED's step plot, as "
                & "Step_Plot.Draw makes it</title>");
      Put_Line (F, "<desc id=""d"">The 128 by 64 pixels motor_host drew "
                & "from the control job on the model motor: a step from "
                & "0 to 200 rpm and then to 100 rpm, the speed as a "
                & "solid line, the target dotted.</desc>");
      Put_Line (F, "<rect width=""128"" height=""64"" fill=""#191919""/>");
      for Y in 0 .. Step_Plot.Height - 1 loop
         X := 0;
         while X < Step_Plot.Width loop
            if Step_Plot.Is_Set (P, X, Y) then
               declare
                  From : constant Natural := X;
               begin
                  while X < Step_Plot.Width
                    and then Step_Plot.Is_Set (P, X, Y)
                  loop
                     X := X + 1;
                  end loop;
                  Put_Line (F, "<rect x=""" & Image (From) & """ y="""
                            & Image (Y) & """ width="""
                            & Image (X - From)
                            & """ height=""1"" fill=""#f0f0f0""/>");
               end;
            else
               X := X + 1;
            end if;
         end loop;
      end loop;
      Put_Line (F, "</svg>");
      Close (F);
   end Write_SVG;

   procedure Plot_Test is
      T : Step_Plot.Trace (0 .. History - 1);
      P : Step_Plot.Pages;
      Lit : Natural := 0;
   begin
      Begin_Run;
      for Ms in 1 .. 1_280 loop
         if Ms = 200 then
            Console_Orders.Set_Target (2_000);
         elsif Ms = 800 then
            Console_Orders.Set_Target (1_000);
         end if;
         Period;
      end loop;
      for I in T'Range loop
         declare
            S : constant Sample := Recorder.Get (History - 1 - I);
         begin
            T (I) := (Integer (S.Target), Integer (S.Speed));
         end;
      end loop;
      declare
         L : constant Sample := Recorder.Latest;
      begin
         Step_Plot.Draw
           (P, T,
            Step_Plot.Header (Integer (L.Target), Integer (L.Speed)),
            Step_Plot.Footer (180, L.Duty * 100 / Full_Level));
      end;
      for Y in 0 .. Step_Plot.Height - 1 loop
         for X in Step_Plot.Column loop
            if Step_Plot.Is_Set (P, X, Y) then
               Lit := Lit + 1;
            end if;
         end loop;
      end loop;
      Check ("plot: 128 samples drawn, " & Image (Lit) & " pixels lit",
             Lit > 300);
      Check ("plot: header " & Step_Plot.Header (1_000, 998),
             Step_Plot.Header (1_000, 998) = "set 100 is 100");
      Check ("plot: footer " & Step_Plot.Footer (305, 42),
             Step_Plot.Footer (305, 42) = "0.31A d 42%");
      if SVG_Path /= "" then
         Write_SVG (P, SVG_Path);
         Put_Line ("   written to " & SVG_Path);
      end if;
   end Plot_Test;
begin
   Bridge_Tests;
   Encoder_Tests;
   PIO_Tests;
   Control_Tests;
   Windup_Tests;
   Fault_Tests;
   Timing_Tests;
   Plot_Test;
   if Failures = 0 then
      Put_Line ("all motor host tests passed");
   else
      Put_Line (Image (Failures) & " FAILED");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Motor_Host;
