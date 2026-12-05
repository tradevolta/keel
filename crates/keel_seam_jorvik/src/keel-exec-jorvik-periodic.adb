--  SPDX-License-Identifier: Apache-2.0
with Keel.Time.Jorvik;

package body Keel.Exec.Jorvik.Periodic is
   use type Keel.Time.Time;

   Books : Ledger;

   procedure Run is
      S : Keel.Exec.Schedule.State;
      Release : Keel.Time.Time;
      Began, Ended : Keel.Time.Time;
   begin
      Books.Wait_Open;
      S := Keel.Exec.Schedule.Start (Keel.Time.Jorvik.Clock, Phase);
      loop
         Release := S.Next;
         Keel.Time.Jorvik.Wait_Until (Release);
         Began := Keel.Time.Jorvik.Clock;
         Job;
         Ended := Keel.Time.Jorvik.Clock;
         Keel.Exec.Schedule.Advance (S, Ended, Period);
         Books.Record_Run (S, Ended - Began, Began - Release);
      end loop;
   end Run;

   procedure Start is
   begin
      Books.Open;
   end Start;

   function Statistics return Keel.Exec.Jorvik.Statistics is (Books.Get);

   procedure Clear is
   begin
      Books.Clear;
   end Clear;

   function Releases return Natural is
     (Natural (Long_Long_Integer'Min
                 (Books.Get.Releases, Long_Long_Integer (Natural'Last))));
   function Overruns return Natural is
     (Natural (Long_Long_Integer'Min
                 (Books.Get.Overruns, Long_Long_Integer (Natural'Last))));

   package Fits is new Keel.Exec.Periodic_Signature
     (Start, Releases, Overruns);
   pragma Unreferenced (Fits);
end Keel.Exec.Jorvik.Periodic;
