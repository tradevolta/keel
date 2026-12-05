--  SPDX-License-Identifier: Apache-2.0
--  Keel.Drivers.TB6612: Toshiba's dual H-bridge for DC motors, as
--  on Adafruit's breakout (datasheet 2012-11-01). A channel has two
--  direction inputs, IN1 and IN2, and a PWM input; STBY puts the
--  chip in standby. Pins_For is the datasheet's table "H-SW Control
--  Function". While PWM is low the bridge brakes, so a duty drives
--  and brakes the motor in turn. A Channel adds two interlocks: it
--  drives nothing until it is armed, and arming needs a zero
--  command; and its command moves at most Max_Step a period, so a
--  reversal can't slam the motor from full one way to full the
--  other.
with Keel.GPIO; use Keel.GPIO;

package Keel.Drivers.TB6612
  with Pure, SPARK_Mode
is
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

   --  Commands in PWM levels: Full is the level that keeps PWM
   --  high; plus is clockwise
   Max_Full : constant := 2**16;
   subtype Full_Scale is Positive range 1 .. Max_Full;
   subtype Command is Integer range -Max_Full .. Max_Full;

   function Clamp (C : Command; Full : Full_Scale) return Command is
     (if C > Full then Full elsif C < -Full then -Full else C);

   --  From From toward To by at most Max_Step
   function Toward (From, To : Command; Max_Step : Full_Scale)
     return Command
   is (if To > From and then To - From > Max_Step then From + Max_Step
       elsif To < From and then From - To > Max_Step
       then From - Max_Step
       else To);

   function Mode_For (C : Command) return Mode is
     (if C > 0 then Clockwise
      elsif C < 0 then Counter_Clockwise
      else Short_Brake);

   type Channel is private;

   function Armed (C : Channel) return Boolean;
   --  The command applied now: always 0 while disarmed
   function Applied (C : Channel) return Command;

   function Disarmed return Channel
     with Post => not Armed (Disarmed'Result)
                  and then Applied (Disarmed'Result) = 0;

   --  Arm only while asked for nothing: Done says it is armed
   procedure Arm
     (C : in out Channel; Want : Command; Done : out Boolean)
     with Post => Done = (Armed (C'Old) or else Want = 0)
                  and then Armed (C) = Done
                  and then Applied (C) = Applied (C'Old);

   procedure Disarm (C : out Channel)
     with Post => not Armed (C) and then Applied (C) = 0;

   --  One period: the mode and the PWM level for Want
   procedure Decide
     (C : in out Channel;
      Want : Command;
      Full : Full_Scale;
      Max_Step : Full_Scale;
      M : out Mode;
      Duty : out Natural)
     with Post =>
       Duty <= Full
       and then Armed (C) = Armed (C'Old)
       and then
         (if Armed (C) then
            Applied (C)
            = Toward (Clamp (Applied (C'Old), Full),
                      Clamp (Want, Full), Max_Step)
            and then M = Mode_For (Applied (C))
            and then Duty = abs Applied (C)
          else Applied (C) = 0 and then M = Standby
               and then Duty = 0);
private
   type Channel is record
      Is_Armed : Boolean := False;
      Now : Command := 0;
   end record
     with Dynamic_Predicate => Channel.Is_Armed or else Channel.Now = 0;

   function Armed (C : Channel) return Boolean is (C.Is_Armed);
   function Applied (C : Channel) return Command is (C.Now);
end Keel.Drivers.TB6612;
