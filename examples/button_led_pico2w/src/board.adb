--  SPDX-License-Identifier: Apache-2.0
with Keel.GPIO; use Keel.GPIO;
with Keel.IO.RP2350;
with Keel.Time.Bare;
with Keel.Trace;

package body Board
  with SPARK_Mode => Off
is
   use type Keel.Status;

   Controller : aliased Keel.IO.RP2350.Controller;
   Button     : aliased Keel.IO.Line;
   LED        : aliased Keel.IO.Line;

   procedure Initialize is
      Stat : Keel.Status;
   begin
      Keel.Trace.Initialize;
      Keel.Time.Bare.Start (12_000_000);
      Keel.IO.RP2350.Initialize (Controller);

      Keel.IO.Open
        (Controller, 16,
         (Kind => Keel.IO.Input, Bias => Pull_Up),
         Button, Stat);
      Check (Stat, "GP16 button");

      Keel.IO.Open
        (Controller, 15,
         (Kind => Keel.IO.Output,
          Initial => Low,
          Slew => Slow,
          Open_Drain => False),
         LED, Stat);
      Check (Stat, "GP15 LED");
   end Initialize;

   function Now return Keel.Time.Time is
     (Keel.Time.Bare.Clock);

   function Button_Line return not null access Keel.IO.Line is
     (Button'Access);

   function LED_Line return not null access Keel.IO.Line is
     (LED'Access);

   procedure Check (Stat : Keel.Status; What : String) is
   begin
      if Stat /= Keel.Ok then
         Keel.Trace.Put_Line
           ("button_led: " & What & ": " & Stat'Image);
         loop
            null;
         end loop;
      end if;
   end Check;
end Board;
