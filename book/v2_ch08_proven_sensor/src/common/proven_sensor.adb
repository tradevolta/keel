--  SPDX-License-Identifier: Apache-2.0
--  Proven sensor: an SHT40 sampled once a second by the proved
--  sampler, its readings queued in the proved ring, and every eight
--  of them summarized by the proved window and printed.
with Board;
with Console_Log;  use Console_Log;
with Keel;         use Keel;
with Samples;      use Samples;
with Sampler;
with Sensor_Bus;
with Text;         use Text;
with Window;

procedure Proven_Sensor is
   package Run is new Sampler (Sensor_Bus.Signature);

   --  Readings to collect before a summary
   Batch : constant := 8;

   State : Run.State;
   Queue : Rings.Ring;
   Stat  : Keel.Status;
   Sum   : Window.Summary;

   function Count (C : Run.Counter) return String is
     (Image (Natural (Run.Counter'Pos (C) mod 2**30)));
begin
   Board.Initialize;
   Sensor_Bus.Open (Stat);
   Log.Info ("proven sensor, keel " & Keel.Version & " on "
             & Board.Name & ", " & Sensor_Bus.Name);
   if Stat /= Ok then
      Log.Error ("i2c: " & Stat'Image);
      loop
         Board.Idle;
      end loop;
   end if;
   loop
      Run.Step (State, Sensor_Bus.Port, Queue);
      if Rings.Length (Queue) >= Batch then
         Window.Drain (Queue, Sum);
         Log.Info ("window: " & Image (Sum.Count) & " readings from "
                   & Image (Sum.First) & " ms, T min "
                   & Fixed (Sum.Min, 2) & " mean "
                   & Fixed (Sum.Mean, 2) & " max "
                   & Fixed (Sum.Max, 2) & " C");
         Log.Info ("counts: pushed " & Count (Run.Pushed (State))
                   & ", dropped " & Count (Run.Dropped (State))
                   & ", rejected " & Count (Run.Rejected (State))
                   & ", restarts " & Count (Run.Restarts (State)));
      end if;
      Board.Idle;
   end loop;
end Proven_Sensor;
