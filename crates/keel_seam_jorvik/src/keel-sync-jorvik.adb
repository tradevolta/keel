--  SPDX-License-Identifier: Apache-2.0
with Keel.Time.Jorvik;

package body Keel.Sync.Jorvik is
   use type Ada.Real_Time.Time;
   use type Keel.Time.Time;

   protected body Gate is
      procedure Signal is
      begin
         Set := True;
      end Signal;

      procedure Expire
        (T : in out Ada.Real_Time.Timing_Events.Timing_Event) is
      begin
         Expired := True;
      end Expire;

      procedure Forget is
      begin
         Expired := False;
      end Forget;

      --  The event wins if both are true: a signal at the deadline
      --  is not a timeout
      entry Wait (Timed_Out : out Boolean) when Set or else Expired is
      begin
         Timed_Out := not Set;
         if Set then
            Set := False;
         else
            Expired := False;
         end if;
      end Wait;

      function Is_Set return Boolean is (Set);
   end Gate;

   procedure Signal (E : in out Event) is
   begin
      E.Gate.Signal;
   end Signal;

   function Is_Set (E : Event) return Boolean is (E.Gate.Is_Set);

   procedure Wait (E : in out Event) is
      Timed_Out : Boolean;
   begin
      E.Gate.Wait (Timed_Out);
   end Wait;

   procedure Wait
     (E : in out Event; Deadline : Keel.Time.Time; Stat : out Status)
   is
      use Ada.Real_Time.Timing_Events;
      Timed_Out : Boolean;
      Cancelled : Boolean;
   begin
      if Deadline <= Keel.Time.Jorvik.Clock and then not E.Gate.Is_Set then
         Stat := Timeout;
         return;
      end if;
      Set_Handler
        (E.Timer, Keel.Time.Jorvik.To_Real_Time (Deadline),
         E.Gate.Expire'Unrestricted_Access);
      E.Gate.Wait (Timed_Out);
      --  After this the timer will not fire, or has fired already
      Cancel_Handler (E.Timer, Cancelled);
      E.Gate.Forget;
      Stat := (if Timed_Out then Timeout else Ok);
   end Wait;

   --  The Jorvik backend fits the seam: these fail to compile if not
   package Fits is new Keel.Sync.Event_Signature
     (Event, Signal, Wait, Is_Set);
   pragma Unreferenced (Fits);
   package Fits_Deadline is new Keel.Sync.Deadline_Signature
     (Event, Wait);
   pragma Unreferenced (Fits_Deadline);
end Keel.Sync.Jorvik;
