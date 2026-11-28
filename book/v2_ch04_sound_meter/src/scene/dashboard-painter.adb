--  SPDX-License-Identifier: Apache-2.0
with Keel.UI; use Keel.UI;
with Keel.UI.Canvas.Widgets;

package body Dashboard.Painter is
   package W is new Screen.Widgets;

   --  Top to bottom: the dial, and under its pivot the level, the
   --  weighting and the state; the maximum, the alarm and six
   --  seconds of history along the bottom
   Title_Box : constant Rect := (X => 0, Y => 4, Width => 240,
                                 Height => 12);
   Dial      : constant W.Gauge_Style :=
     (X => 120, Y => 120, Radius => 100, Band => 18, Ink => Moss,
      others => <>);
   Level_Box : constant Rect := (X => 0, Y => 132, Width => 240,
                                 Height => 28);
   Unit_Box  : constant Rect := (X => 0, Y => 162, Width => 240,
                                 Height => 16);
   State_Box : constant Rect := (X => 0, Y => 180, Width => 240,
                                 Height => 12);
   Max_Box   : constant Rect := (X => 8, Y => 198, Width => 104,
                                 Height => 18);
   Max_Name  : constant Rect := (X => 8, Y => 218, Width => 104,
                                 Height => 10);
   Alarm_Box : constant Rect := (X => 8, Y => 228, Width => 104,
                                 Height => 10);
   Past_Box  : constant Rect := (X => 128, Y => 198, Width => 104,
                                 Height => 26);
   Span_Box  : constant Rect := (X => 128, Y => 228, Width => 104,
                                 Height => 10);

   function State_Name (S : Mode) return String is
     (case S is
        when Settling  => "settling",
        when Listening => "listening",
        when Chiming   => "chime",
        when Quiet     => "no signal");

   procedure Paint (C : in out Screen.Canvas; R : Readings) is
      Past : W.Series (1 .. History_Length);
      Loud : constant Boolean :=
        R.State = Listening and then R.Level >= R.Threshold;
   begin
      for I in Past'Range loop
         Past (I) := R.Past (I);
      end loop;
      Screen.Clear (C, Night);
      W.Label (C, Title_Box, "sound level", Muted, Night,
               Align => W.Center);
      W.Gauge (C, (Dial with delta Ink => (if Loud then Rust else Moss)),
               R.Needle);
      W.Label (C, Level_Box,
               (if R.State in Settling | Quiet then "--.-"
                else dB_Image (R.Level)),
               Paper, Night, Scale => 3, Align => W.Center);
      W.Label (C, Unit_Box, (if R.A_Weighted then "dBA" else "dBZ"),
               Gold, Night, Scale => 2, Align => W.Center);
      W.Label (C, State_Box, State_Name (R.State),
               (if R.State = Chiming then Rust else Muted), Night,
               Align => W.Center);
      W.Label (C, Max_Box, dB_Image (R.Max), Sky, Night, Scale => 2);
      W.Label (C, Max_Name, "max", Muted, Night);
      W.Label (C, Alarm_Box, "alarm " & dB_Image (R.Threshold), Muted,
               Night);
      W.Sparkline (C, Past_Box, Past, Moss, Night);
      W.Label (C, Span_Box, "last 6 s", Muted, Night, Align => W.Right);
   end Paint;
end Dashboard.Painter;
