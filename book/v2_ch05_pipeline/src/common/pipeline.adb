--  SPDX-License-Identifier: Apache-2.0
with Keel.Filter;
with Keel.Time.Jorvik;
with Pipeline_Display;
with Pipeline_Scene;
with Task_Stats;

package body Pipeline is
   use type Keel.Time.Time;

   Shown_Every : constant := 3;   --  every third sample is drawn
   Window      : constant := 2;   --  the median's raw values to keep
   Shift       : constant Keel.Filter.Shift_Count := 2;

   --  What the filter keeps between its jobs; only the filter's
   --  task touches it, so it is not protected
   type Channel is record
      Older, Old : Keel.Filter.Reading := 0;
      Smooth     : Keel.Filter.Smoother := Keel.Filter.Start (0);
   end record;

   Temp, Humid, Press : Channel;
   Primed   : Natural := 0;
   Jobs     : Natural := 0;
   Screen   : Pipeline_Scene.Readings;
   Spike_N  : Natural := 0;

   protected Newest is
      procedure Put (F : Filtered);
      function Get return Filtered;
   private
      Value : Filtered;
   end Newest;

   protected body Newest is
      procedure Put (F : Filtered) is
      begin
         Value := F;
      end Put;
      function Get return Filtered is (Value);
   end Newest;

   function Latest return Filtered is (Newest.Get);

   function Lost return Natural is
     (Natural (Buffer.Counts.Lost));
   function Frames return Natural is (Pipeline_Display.Frames);

   Count : Natural := 0;

   procedure Sample_Job is
      Slot : constant Buffer.Element_Access := Buffer.Claim;
      Swapped : Boolean;
   begin
      Count := Count + 1;
      Slot.all := (Seq   => Count,
                   At_Ms => Natural (Keel.Time.Jorvik.Clock / 1_000),
                   others => <>);
      Sensors.Read (Slot.all);
      Buffer.Publish (Swapped);
   end Sample_Job;

   --  One channel: the median of the last three raw values, then the
   --  smoother. A value the median changed counts as a spike.
   procedure Step (C : in out Channel; Raw : Keel.Filter.Reading) is
      Mid : constant Keel.Filter.Reading :=
        Keel.Filter.Median3 (C.Older, C.Old, Raw);
   begin
      if Primed < Window then
         C.Smooth := Keel.Filter.Start (Raw);
      else
         if Mid /= Raw then
            Spike_N := Spike_N + 1;
         end if;
         Keel.Filter.Update (C.Smooth, Mid, Shift);
      end if;
      C.Older := C.Old;
      C.Old := Raw;
   end Step;

   procedure Filter_Job is
      Item : Buffer.Element_Access;
      Got  : Boolean;
      Raw  : Sensors.Sample;
   begin
      Buffer.Acquire (Item, Got);
      if not Got then
         return;
      end if;
      Raw := Item.all;
      Buffer.Release;
      if not Raw.Good then
         return;
      end if;
      Step (Temp, Raw.Centi_C);
      Step (Humid, Raw.Centi_RH);
      Step (Press, Raw.Pascals);
      Primed := Primed + 1;
      Newest.Put
        ((Seq      => Raw.Seq,
          Centi_C  => Keel.Filter.Value (Temp.Smooth),
          Centi_RH => Natural'Max (0, Keel.Filter.Value (Humid.Smooth)),
          Pascals  => Natural'Max (0, Keel.Filter.Value (Press.Smooth)),
          Spikes   => Spike_N));
      Jobs := Jobs + 1;
      if Jobs mod Shown_Every = 0 and then Pipeline_Display.Is_Ready then
         declare
            F : constant Filtered := Newest.Get;
         begin
            Screen.Centi_C := F.Centi_C;
            Screen.Centi_RH := F.Centi_RH;
            Screen.Pascals := F.Pascals;
            Screen.Seq := F.Seq;
            Screen.Sampler := Task_Stats.Get (Task_Stats.Sampler).Load;
            Screen.Filter := Task_Stats.Get (Task_Stats.Filter).Load;
            Pipeline_Scene.Push (Screen, F.Centi_C);
            Pipeline_Display.Show (Screen);
         end;
      end if;
   end Filter_Job;
end Pipeline;
