--  SPDX-License-Identifier: Apache-2.0
--  Keel.IO.Gestures (experimental): a button's press, release,
--  click, double click and hold, from a debounced level and the
--  time. No pin, no clock, no queue that grows: a state machine
--  that GNATprove proves free of run-time errors, and that runs
--  the same on a board, in a task or in a host test.
--
--  A click is certain only when the double-click window after its
--  release has passed with no new press. A press inside the window
--  makes the next release a Double_Click. A hold (Long_Press held
--  down) is reported once, while the button is still down, and the
--  release that follows makes no click.
with Keel.Time;

package Keel.IO.Gestures
  with Pure, SPARK_Mode
is
   use type Keel.Time.Time;

   type Event_Kind is
     (None, Pressed, Released, Click, Double_Click, Hold);

   --  Stamp: when it happened. Length: how long the button was down
   --  (Released and Hold), else 0.
   type Event is record
      Kind   : Event_Kind := None;
      Stamp  : Keel.Time.Time := 0;
      Length : Keel.Time.Time_Span := 0;
   end record;

   type Timing is record
      Long_Press   : Positive_Span := Keel.Time.Milliseconds (800);
      Double_Click : Positive_Span := Keel.Time.Milliseconds (300);
   end record;

   Max_Queued : constant := 8;

   type State is private;

   --  The times kept are in order and no later than Max_Clock
   function Valid (S : State) return Boolean;
   --  The time of the last Reset or Step
   function Last_Time (S : State) return Keel.Time.Time;
   --  The debounced level, as pressed or not
   function Is_Pressed (S : State) return Boolean;
   function Queued (S : State) return Natural
     with Post => Queued'Result <= Max_Queued;
   --  Events lost because the queue was full
   function Dropped (S : State) return Natural;

   procedure Reset
     (S       : out State;
      T       : Timing;
      Pressed : Boolean;
      Now     : Keel.Time.Time)
     with Pre  => Now <= Keel.Time.Max_Clock,
          Post => Valid (S) and then Last_Time (S) = Now
                  and then Is_Pressed (S) = Pressed
                  and then Queued (S) = 0 and then Dropped (S) = 0;

   --  Feed the debounced level at time Now
   procedure Step
     (S       : in out State;
      Pressed : Boolean;
      Now     : Keel.Time.Time)
     with Pre  => Valid (S) and then Now <= Keel.Time.Max_Clock
                  and then Now >= Last_Time (S),
          Post => Valid (S) and then Last_Time (S) = Now
                  and then Is_Pressed (S) = Pressed
                  and then Dropped (S) >= Dropped (S'Old);

   --  The oldest queued event, or one of kind None
   procedure Next (S : in out State; E : out Event)
     with Pre  => Valid (S),
          Post => Valid (S)
                  and then Last_Time (S) = Last_Time (S'Old)
                  and then Is_Pressed (S) = Is_Pressed (S'Old)
                  and then
                    (if Queued (S'Old) = 0
                     then E.Kind = None and then Queued (S) = 0
                     else Queued (S) = Queued (S'Old) - 1);

private
   type Slot is mod Max_Queued;
   type Event_Array is array (Slot) of Event;

   type State is record
      Times        : Timing;
      Last         : Keel.Time.Time := 0;
      Down         : Boolean := False;
      Down_At      : Keel.Time.Time := 0;
      Hold_Sent    : Boolean := False;
      Click_Due    : Boolean := False;
      Released_At  : Keel.Time.Time := 0;
      Queue        : Event_Array := [others => (None, 0, 0)];
      Head         : Slot := 0;
      Count        : Natural range 0 .. Max_Queued := 0;
      Lost         : Natural := 0;
   end record;

   function Valid (S : State) return Boolean is
     (S.Last <= Keel.Time.Max_Clock
      and then S.Down_At <= S.Last
      and then S.Released_At <= S.Last);

   function Last_Time (S : State) return Keel.Time.Time is (S.Last);
   function Is_Pressed (S : State) return Boolean is (S.Down);
   function Queued (S : State) return Natural is (S.Count);
   function Dropped (S : State) return Natural is (S.Lost);
end Keel.IO.Gestures;
