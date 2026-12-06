--  SPDX-License-Identifier: Apache-2.0
--  Two tasks and what they share. Sampler runs every 100 ms and
--  publishes a sample through a double buffer; Alarm waits on an
--  event that Sampler signals when a sample goes over a limit.
with Keel.Exec.Jorvik;
with Keel.Sync.Jorvik.Double_Buffer;

package Demo_Tasks is
   type Sample is record
      Seq   : Natural := 0;
      Value : Integer := 0;
   end record;

   package Samples is new Keel.Sync.Jorvik.Double_Buffer (Sample);

   --  Release both tasks: they exist from the start but wait
   procedure Start;
   function Sampler_Stats return Keel.Exec.Jorvik.Statistics;
   function Alarms return Natural;
end Demo_Tasks;
