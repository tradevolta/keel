--  SPDX-License-Identifier: Apache-2.0
with Keel.UI; use Keel.UI;
with Keel.UI.Canvas.Widgets;

package body Pipeline_Scene.Painter is
   package W is new Screen.Widgets;

   --  Top to bottom: the title; the temperature; the humidity on
   --  the gauge, the pressure beside it; the past; each core's load
   Title_Box : constant Rect := (X => 0, Y => 6, Width => 240,
                                 Height => 10);
   Temp_Box  : constant Rect := (X => 0, Y => 22, Width => 240,
                                 Height => 30);
   Dial      : constant W.Gauge_Style :=
     (X => 120, Y => 150, Radius => 80, Band => 14, others => <>);
   RH_Box    : constant Rect := (X => 0, Y => 128, Width => 240,
                                 Height => 18);
   RH_Name   : constant Rect := (X => 0, Y => 148, Width => 240,
                                 Height => 10);
   Hpa_Box   : constant Rect := (X => 0, Y => 162, Width => 240,
                                 Height => 18);
   Past_Box  : constant Rect := (X => 8, Y => 184, Width => 224,
                                 Height => 24);
   Load_1    : constant Rect := (X => 8, Y => 216, Width => 112,
                                 Height => 10);
   Load_2    : constant Rect := (X => 120, Y => 216, Width => 112,
                                 Height => 10);
   Seq_Box   : constant Rect := (X => 8, Y => 228, Width => 224,
                                 Height => 10);

   function Percent (V : Per_Mille) return String is
      S : constant String := Natural'Image ((V + 5) / 10);
   begin
      return S (S'First + 1 .. S'Last) & "%";
   end Percent;

   procedure Paint (C : in out Screen.Canvas; R : Readings) is
      Past : W.Series (1 .. History_Length);
   begin
      for I in Past'Range loop
         Past (I) := R.Past (I);
      end loop;
      Screen.Clear (C, Night);
      W.Label (C, Title_Box, "pipeline, two cores", Muted, Night,
               Align => W.Center);
      W.Label (C, Temp_Box, Fixed (R.Centi_C, 1, 2) & " C", Paper,
               Night, Scale => 3, Align => W.Center);
      W.Gauge (C, Dial, Per_Mille (Natural'Min (R.Centi_RH / 10, 1_000)));
      W.Label (C, RH_Box, Fixed (R.Centi_RH, 1, 2) & "%", Gold, Night,
               Scale => 2, Align => W.Center);
      W.Label (C, RH_Name, "humidity", Muted, Night, Align => W.Center);
      W.Label (C, Hpa_Box, Fixed (R.Pascals, 1, 2) & " hPa", Sky, Night,
               Scale => 2, Align => W.Center);
      W.Sparkline (C, Past_Box, Past, Moss, Night);
      W.Label (C, Load_1, "core 1 " & Percent (R.Sampler), Muted, Night);
      W.Label (C, Load_2, "core 2 " & Percent (R.Filter), Muted, Night,
               Align => W.Right);
      W.Label (C, Seq_Box, "sample " & Natural'Image (R.Seq), Muted,
               Night, Align => W.Center);
   end Paint;
end Pipeline_Scene.Painter;
