--  SPDX-License-Identifier: Apache-2.0
--  The pipeline: the sampler's job reads the sensors every 100 ms
--  and publishes a sample; the filter's job, on the other core,
--  takes it, filters it and, every third time, shows it. The two
--  never wait for each other: they meet in one double buffer.
with Keel.Sync.Jorvik.Double_Buffer;
with Sensors;

package Pipeline is
   Period_Us : constant := 100_000;

   package Buffer is
     new Keel.Sync.Jorvik.Double_Buffer (Sensors.Sample);

   --  What the filter has made of the samples so far
   type Filtered is record
      Seq      : Natural := 0;
      Centi_C  : Integer := 0;
      Centi_RH : Natural := 0;
      Pascals  : Natural := 0;
      Spikes   : Natural := 0;     --  raw values the median threw out
   end record;
   function Latest return Filtered;

   --  The sampler's job: one sample, from start of conversion to
   --  publication
   procedure Sample_Job;

   --  The filter's job: the newest sample, if there is one, and
   --  the screen
   procedure Filter_Job;

   --  Samples the filter never saw, and frames shown
   function Lost return Natural;
   function Frames return Natural;
end Pipeline;
