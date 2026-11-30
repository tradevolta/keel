--  SPDX-License-Identifier: Apache-2.0
--  Keel.Sync.Jorvik: the seam's events on the Ada runtime. An Event
--  is a protected object whose entry has the event as its barrier,
--  so a task that waits is queued by the runtime, not looping. The
--  wait with a deadline arms a timing event that opens the same
--  barrier at the deadline. Both fit the signatures of Keel.Sync, so
--  a driver written against them runs on either backend.
with Ada.Real_Time.Timing_Events;
with Keel.Time;
with System;

package Keel.Sync.Jorvik
is
   protected type Gate
     (Ceiling : System.Any_Priority := System.Interrupt_Priority'Last)
     with Priority => Ceiling
   is
      --  From a handler or a task, never waits
      procedure Signal;
      --  Open the barrier at a deadline: a timing event's handler
      procedure Expire
        (T : in out Ada.Real_Time.Timing_Events.Timing_Event);
      --  Forget an expiry that came after the event was taken
      procedure Forget;
      --  One waiter. Timed_Out: the deadline opened the barrier.
      entry Wait (Timed_Out : out Boolean);
      function Is_Set return Boolean;
   private
      Set     : Boolean := False;
      Expired : Boolean := False;
   end Gate;

   --  Make one, at library level, for each event
   type Event is limited record
      Gate  : Sync.Jorvik.Gate;
      Timer : Ada.Real_Time.Timing_Events.Timing_Event;
   end record;

   procedure Signal (E : in out Event) with Inline;
   --  From a task, outside any protected action
   procedure Wait (E : in out Event);
   function Is_Set (E : Event) return Boolean with Inline;

   --  As Wait, but not past Deadline on Keel.Time.Jorvik's clock.
   --  Timeout: the deadline came first, and E is as it was.
   procedure Wait
     (E : in out Event; Deadline : Keel.Time.Time; Stat : out Status);
end Keel.Sync.Jorvik;
