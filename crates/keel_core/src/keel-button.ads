--  SPDX-License-Identifier: Apache-2.0
--  Keel.Button turns a raw digital input into application-level events.
--  It is deliberately a polled state machine:
--
--    * no heap allocation, callbacks, tasks, or hidden timers;
--    * time is an explicit parameter, so behavior is deterministic in
--      host tests and can be called from a cooperative scheduler;
--    * debounce, click, double-click, and hold windows are configuration;
--    * a small fixed event queue preserves events between polls.
--
--  The application still owns the input line. A board maps the logical
--  button to a controller pin and an electrical polarity.
with Keel.GPIO;
with Keel.IO;
with Keel.Time;

package Keel.Button
  with SPARK_Mode => Off
is
   type Event_Kind is
     (None,
      Pressed,
      Released,
      Click,
      Double_Click,
      Hold);

   type Event is record
      Kind     : Event_Kind := None;
      Stamp    : Keel.Time.Time := Keel.Time.Time'First;
      Duration : Keel.Time.Time_Span := 0;
   end record;

   type Configuration is record
      Debounce     : Keel.Time.Duration := Keel.Time.Milliseconds (20);
      Long_Press   : Keel.Time.Duration := Keel.Time.Milliseconds (800);
      Double_Click : Keel.Time.Duration := Keel.Time.Milliseconds (300);
      Polarity     : Keel.GPIO.Polarity := Keel.GPIO.Active_Low;
   end record;

   Default_Configuration : constant Configuration := (others => <>);

   Max_Events : constant := 8;

   type Button is limited private;

   procedure Initialize
     (B      : out Button;
      Config : Configuration := Default_Configuration);

   --  Sample the line and return the next queued event, if any. It is
   --  safe to call from a cooperative scheduler at a regular cadence;
   --  callers must not call it concurrently with themselves.
   procedure Poll
     (B     : in out Button;
      L     : in out Keel.IO.Line;
      Now   : Keel.Time.Time;
      Event : out Keel.Button.Event);

   --  The debounced logical state. A held button remains pressed until
   --  release even after Hold has been emitted.
   function Is_Pressed (B : Button) return Boolean;

   --  The raw electrical state from the most recent successful Poll.
   function Is_Down (B : Button) return Boolean;

   function Held_For
     (B   : Button;
      Now : Keel.Time.Time) return Keel.Time.Time_Span;

private
   type Event_Index is mod Max_Events;
   type Event_Array is array (Event_Index) of Event;

   type Button is limited record
      Config          : Configuration := Default_Configuration;
      Initialized     : Boolean := False;
      Raw             : Keel.GPIO.Level := Keel.GPIO.High;
      Stable          : Keel.GPIO.Level := Keel.GPIO.High;
      Candidate       : Keel.GPIO.Level := Keel.GPIO.High;
      Candidate_Since : Keel.Time.Time := Keel.Time.Time'First;
      Pressed         : Boolean := False;
      Press_At        : Keel.Time.Time := Keel.Time.Time'First;
      Long_Fired      : Boolean := False;
      Last_Release_At : Keel.Time.Time := Keel.Time.Time'First;
      Have_Release    : Boolean := False;
      Pending_Click   : Boolean := False;
      Pending_At      : Keel.Time.Time := Keel.Time.Time'First;
      Events          : Event_Array :=
        [others => (Kind => None, Stamp => 0, Duration => 0)];
      Head            : Event_Index := 0;
      Tail            : Event_Index := 0;
      Count           : Natural := 0;
   end record;
end Keel.Button;
