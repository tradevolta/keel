--  SPDX-License-Identifier: Apache-2.0
with Commands; use Commands;
with Console_Shell; use Console_Shell;
with Interfaces;
with Keel;
with Keel.CLI.Words; use Keel.CLI.Words;
with Keel.Control.PID;
with Keel.Time;
with Motor_Control; use Motor_Control;
with Motor_IO;
with Motor_Tasks;
with Supervisor;
with Text;

package body Motor_Commands is
   use type Keel.Control.Wide;
   use type Keel.Time.Time_Span;
   use type Motor_Tasks.Task_Name;

   --  Tenths of rpm as "198.4"
   function RPM (D : Deci_RPM) return String is
     (Text.Fixed (Integer (D), 1));

   procedure Show is
      O : constant Orders := Console_Orders.Get;
      S : constant Sample := Recorder.Latest;
   begin
      Put_Line ("target " & RPM (O.Target) & " rpm"
                & (if O.Use_Pot then " (pot)" else "")
                & ", speed " & RPM (S.Speed) & " rpm, duty "
                & Image (S.Duty * 100 / Motor_IO.Full) & "%");
      Put_Line ((if Motor_IO.Is_Armed then "armed" else "standby")
                & ", fault " & Guard.Tripped'Image & ", bound "
                & Image (Integer (Guard.Limit) * 100 / Motor_IO.Full)
                & "%, " & Image (Supervisor.Milliamps) & " mA");
   end Show;

   procedure Motor (Args : Arguments) is
      N : Number;
      Good : Boolean;
   begin
      if Count (Args) = 1 then
         Show;
         return;
      elsif Count (Args) /= 2 then
         Put_Line ("motor: motor [arm|stop|pot|clear|<rpm>]");
         return;
      end if;
      declare
         W : constant String := Word (Args, 2);
      begin
         if W = "arm" then
            Console_Orders.Set_Run (True);
         elsif W = "stop" then
            Console_Orders.Set_Run (False);
         elsif W = "pot" then
            Console_Orders.Set_Pot (True);
         elsif W = "clear" then
            Guard.Clear;
         else
            To_Number (W, N, Good);
            if not Good or else abs N * 10 > Integer (Max_Target) then
               Put_Line
                 ("motor: a speed is whole rpm, -" & RPM (Max_Target)
                  & " to " & RPM (Max_Target));
               return;
            end if;
            Console_Orders.Set_Pot (False);
            Console_Orders.Set_Target (Deci_RPM (N * 10));
         end if;
      end;
      Show;
   end Motor;

   procedure Gains (Args : Arguments) is
      G : Keel.Control.PID.Gains := Console_Orders.Get.Gains;
      N : array (1 .. 3) of Number := [others => 0];
      Good : Boolean := True;
      One : Boolean;
   begin
      if Count (Args) = 4 then
         for I in N'Range loop
            To_Number (Word (Args, I + 1), N (I), One);
            Good := Good and then One
              and then N (I)
                       in 0 .. Integer (Keel.Control.PID.Gain'Last);
         end loop;
         if Good then
            G := (Keel.Control.Wide (N (1)), Keel.Control.Wide (N (2)),
                  Keel.Control.Wide (N (3)));
            Console_Orders.Set_Gains (G);
         end if;
      elsif Count (Args) /= 1 then
         Good := False;
      end if;
      if not Good then
         Put_Line ("gains: gains [<kp> <ki> <kd>], in 1/4096");
         return;
      end if;
      Put_Line ("kp " & Image (Integer (G.Kp))
                & ", ki " & Image (Integer (G.Ki))
                & ", kd " & Image (Integer (G.Kd)) & " (1/4096)");
   end Gains;

   function Us (T : Keel.Time.Time_Span) return String is
     (if T = Keel.Time.Time_Span'Last then "-"
      else Image (Integer (T)));

   procedure Timing (Args : Arguments) is
      C : constant Cost := Job_Cost;
      use type Interfaces.Unsigned_32;
   begin
      if Count (Args) = 2 and then Word (Args, 2) = "clear" then
         Motor_Tasks.Clear;
         Put_Line ("timing: cleared");
         return;
      elsif Count (Args) /= 1 then
         Put_Line ("timing: timing [clear]");
         return;
      end if;
      Put_Line
        ("task       cpu runs  over  run/max us  late min/max us");
      for T in Motor_Tasks.Task_Name loop
         declare
            I : constant Motor_Tasks.Info := Motor_Tasks.Describe (T);
         begin
            Put_Line
              ((if T = Motor_Tasks.Control then "control    "
                else "supervisor ")
               & Image (I.CPU) & "   "
               & Image (Natural (I.Stats.Releases))
               & "  " & Image (Natural (I.Stats.Overruns)) & "  "
               & Us (I.Stats.Last_Run) & "/" & Us (I.Stats.Longest_Run)
               & "  " & Us (I.Stats.Least_Late) & "/"
               & Us (I.Stats.Most_Late));
         end;
      end loop;
      Put_Line ("control job: " & Image (Natural (C.Last)) & " cycles, "
                & Image (Natural (C.Most)) & " at most ("
                & Image (Natural (C.Most / 150)) & " us at 150 MHz)");
   end Timing;

   procedure Register is
      procedure Add (Name, Usage : String; Run : not null Handler) is
         Stat : Keel.Status;
         use type Keel.Status;
      begin
         Console_Shell.Register (Name, Usage, Run, Stat);
         pragma Assert (Stat = Keel.Ok);
      end Add;
   begin
      Add ("motor", "motor [arm|stop|pot|clear|<rpm>]", Motor'Access);
      Add ("gains", "gains [<kp> <ki> <kd>]", Gains'Access);
      Add ("timing", "timing [clear]", Timing'Access);
   end Register;
end Motor_Commands;
