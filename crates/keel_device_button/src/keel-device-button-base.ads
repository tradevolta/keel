--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.Button.Base (experimental): nanoFramework's
--  ButtonBase as a pure state machine. Give it the debounced level
--  (pressed or not) and the time on every poll; it returns what
--  happened. No pins and no clock, so a test drives it with any
--  timeline, and the contracts below are proved.
--
--  As in ButtonBase: Button_Down on a press; Holding_Started once
--  the press lasts Holding, if holding is on; on the release,
--  Button_Up and Press (Press even after a hold), Holding_Completed
--  if holding started, and Double_Press if double press is on and
--  this release came within Double_Press of the last one counted.
--  A release that makes a double press starts the count again.
--  One change from ButtonBase: a release that comes too late
--  starts a new window, where ButtonBase forgets it, so a slow
--  press followed by a quick pair still makes a double press.
--  Polled late, a hold that passed Holding is reported on the next
--  poll, even the one that sees the release.
package Keel.Device.Button.Base
  with Pure, SPARK_Mode
is
   use type Keel.Time.Time;
   use type Keel.Time.Time_Span;

   type State is private;

   function Valid (S : State) return Boolean;
   function Is_Pressed (S : State) return Boolean;
   function Is_Holding (S : State) return Boolean;
   --  The time of the last poll
   function Last_Poll (S : State) return Keel.Time.Time;

   --  Start released at Now
   procedure Reset (S : out State; Now : Keel.Time.Time)
     with Pre  => Now <= Keel.Time.Max_Clock,
          Post => Valid (S)
                  and then not Is_Pressed (S)
                  and then not Is_Holding (S)
                  and then Last_Poll (S) = Now;

   procedure Update
     (S       : in out State;
      Config  : Settings;
      Pressed : Boolean;
      Now     : Keel.Time.Time;
      Events  : out Event_Set)
     with
       Pre  => Valid (S)
               and then Now <= Keel.Time.Max_Clock
               and then Now >= Last_Poll (S),
       Post => Valid (S)
               and then Last_Poll (S) = Now
               and then Is_Pressed (S) = Pressed
               and then Events (Button_Down) =
                 (Pressed and then not Is_Pressed (S'Old))
               and then Events (Button_Up) =
                 (not Pressed and then Is_Pressed (S'Old))
               and then Events (Press) = Events (Button_Up)
               and then (if Events (Double_Press) then
                           Events (Press)
                           and then Config.Double_Press_Enabled)
               and then (if Events (Holding_Started) then
                           Config.Holding_Enabled
                           and then not Is_Holding (S'Old))
               and then (if Events (Holding_Completed) then
                           Events (Button_Up)
                           and then Config.Holding_Enabled)
               and then (if not Pressed then not Is_Holding (S))
               and then (if Is_Holding (S) then
                           Is_Holding (S'Old)
                           or else Events (Holding_Started));

private
   type State is record
      Pressed      : Boolean := False;
      Holding      : Boolean := False;
      Down_At      : Keel.Time.Time := 0;
      Counting     : Boolean := False;
      Last_Release : Keel.Time.Time := 0;
      Last         : Keel.Time.Time := 0;
   end record;

   function Valid (S : State) return Boolean is
     (S.Last <= Keel.Time.Max_Clock
      and then S.Down_At <= S.Last
      and then S.Last_Release <= S.Last
      and then (if S.Holding then S.Pressed));

   function Is_Pressed (S : State) return Boolean is (S.Pressed);
   function Is_Holding (S : State) return Boolean is (S.Holding);
   function Last_Poll (S : State) return Keel.Time.Time is (S.Last);
end Keel.Device.Button.Base;
