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
