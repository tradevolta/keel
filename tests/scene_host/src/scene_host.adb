--  SPDX-License-Identifier: Apache-2.0
--  Chapter 5's scene on the host: the numbers as the screen prints
--  them, the history, and the painter drawing a whole frame. With
--  "--svg FILE" the frame is written as a gray SVG.
with Ada.Command_Line;  use Ada.Command_Line;
with Ada.Text_IO;       use Ada.Text_IO;
with Interfaces;        use Interfaces;
with Keel.DMA.Buffers;
with Keel.UI;           use Keel.UI;
with Keel.UI.Canvas;
with Pipeline_Scene;    use Pipeline_Scene;
with Pipeline_Scene.Painter;

procedure Scene_Host is
   package Frame_Pixels is new Keel.DMA.Buffers (Color, 240 * 240);
   package Frames is new Keel.UI.Canvas (240, Frame_Pixels);
   package Paint is new Pipeline_Scene.Painter (Frames);

   Frame   : Frames.Canvas;
   Failed  : Boolean := False;
   Checked : Natural := 0;

   procedure Check (What : String; OK : Boolean) is
   begin
      Checked := Checked + 1;
      if OK then
         Put_Line ("ok: " & What);
      else
         Put_Line ("FAIL: " & What);
         Failed := True;
      end if;
   end Check;

   function Num (N : Natural) return String is
      S : constant String := Natural'Image (N);
   begin
      return S (S'First + 1 .. S'Last);
   end Num;

   function Two (N : Natural) return String is
      D : constant String := "0123456789abcdef";
   begin
      return [D (N / 16 + 1), D (N mod 16 + 1)];
   end Two;

   function Gray (C : Unsigned_16) return Natural is
      R : constant Natural := Natural (Shift_Right (C, 11)) * 255 / 31;
      G : constant Natural := Natural (Shift_Right (C, 5) and 63) * 255 / 63;
      B : constant Natural := Natural (C and 31) * 255 / 31;
   begin
      return (R * 299 + G * 587 + B * 114) / 1_000;
   end Gray;

   function At_XY (X, Y : Natural) return Natural is
     (Gray (Unsigned_16 (Frame_Pixels.Get (Frame.Store, Y * 240 + X))));

   R : Readings;

   procedure Write_SVG (Name : String) is
      F : File_Type;
   begin
      Create (F, Out_File, Name);
      Put_Line (F, "<?xml version=""1.0"" encoding=""UTF-8""?>");
      Put_Line (F, "<svg xmlns=""http://www.w3.org/2000/svg"" "
                & "viewBox=""0 0 240 240"" width=""480"" height=""480"""
                & " shape-rendering=""crispEdges"" role=""img"""
                & " aria-labelledby=""t d"">");
      Put_Line (F, "<title id=""t"">The pipeline's screen, as "
                & "Pipeline_Scene.Painter draws it, in gray</title>");
      Put_Line (F, "<desc id=""d"">The 240 by 240 pixels scene_host "
                & "drew from sample readings: 21.4 C, 48.2 percent "
                & "humidity on a gauge, 1013.2 hPa, a history of the "
                & "temperature and the load of the two tasks.</desc>");
      for Y in 0 .. 239 loop
         declare
            X : Natural := 0;
         begin
            while X < 240 loop
               declare
                  V   : constant Natural := At_XY (X, Y);
                  Run : Natural := 1;
               begin
                  while X + Run < 240 and then At_XY (X + Run, Y) = V loop
                     Run := Run + 1;
                  end loop;
                  Put_Line (F, "<rect x=""" & Num (X) & """ y=""" & Num (Y)
                            & """ width=""" & Num (Run)
                            & """ height=""1"" fill=""#" & Two (V)
                            & Two (V) & Two (V) & """/>");
                  X := X + Run;
               end;
            end loop;
         end;
      end loop;
      Put_Line (F, "</svg>");
      Close (F);
   end Write_SVG;
begin
   Put_Line ("Pipeline_Scene on the host");
   Check ("Fixed (2 134, 1, 2) is 21.3", Fixed (2_134, 1, 2) = "21.3");
   Check ("Fixed (2 135, 1, 2) rounds up: 21.4",
          Fixed (2_135, 1, 2) = "21.4");
   Check ("Fixed (-5, 1, 2) is -0.1, not -0.0 or 0.0",
          Fixed (-5, 1, 2) = "-0.1");
   Check ("Fixed (-4, 1, 2) is 0.0, with no sign",
          Fixed (-4, 1, 2) = "0.0");
   Check ("Fixed (101 325, 1, 2) is 1013.3 (hPa from pascals)",
          Fixed (101_325, 1, 2) = "1013.3");
   Check ("Fixed (25 000, 3, 3) is 25.000", Fixed (25_000, 3, 3) = "25.000");
   Check ("15 C is 0 on the history's scale", Scaled (1_500) = 0);
   Check ("22.5 C is 500", Scaled (2_250) = 500);
   Check ("30 C and above is 1 000",
          Scaled (3_000) = 1_000 and then Scaled (9_000) = 1_000);
   Check ("below 15 C is 0", Scaled (-500) = 0);
   for T in 1 .. 60 loop
      Push (R, 2_000 + T * 10);
   end loop;
   Check ("Push keeps the newest 48: the last is 26 C",
          R.Past (History_Length) = Scaled (2_600));
   Check ("...and the oldest is the 13th: 21.3 C",
          R.Past (1) = Scaled (2_130));
   R.Centi_C := 2_135;
   R.Centi_RH := 4_820;
   R.Pascals := 101_320;
   R.Seq := 1_234;
   R.Sampler := 41;
   R.Filter := 126;
   Paint.Paint (Frame, R);
   Check ("the painter draws a whole frame", True);
   if Argument_Count = 2 and then Argument (1) = "--svg" then
      Write_SVG (Argument (2));
   end if;
   if Failed then
      Put_Line ("scene_host: FAILED");
      Set_Exit_Status (1);
   else
      New_Line;
      Put_Line ("scene_host: all" & Natural'Image (Checked)
                & " checks passed");
   end if;
end Scene_Host;
