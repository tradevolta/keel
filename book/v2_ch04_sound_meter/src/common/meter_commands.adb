--  SPDX-License-Identifier: Apache-2.0
with Audio_Port;
with Commands;        use Commands;
with Console_Shell;   use Console_Shell;
with Dashboard;       use Dashboard;
with Keel;
with Keel.CLI.Words;  use Keel.CLI.Words;
with Meter;

package body Meter_Commands is
   use type Keel.Status;

   function Arg (Args : Arguments; N : Positive) return String
     renames Keel.CLI.Words.Word;

   Bad : constant Integer := Integer'First;

   --  "75", "-1.5", "80.25" as hundredths; Bad if it isn't one
   function Centi_Value (S : String) return Integer is
      Sign   : constant Integer :=
        (if S'Length > 0 and then S (S'First) = '-' then -1 else 1);
      First  : constant Positive :=
        (if Sign < 0 then S'First + 1 else S'First);
      V      : Natural := 0;
      Places : Integer := -1;  --  digits after the point, once seen
   begin
      if First > S'Last then
         return Bad;
      end if;
      for C of S (First .. S'Last) loop
         if C = '.' and then Places < 0 then
            Places := 0;
         elsif C in '0' .. '9' and then Places < 2 and then V < 100_000
         then
            V := V * 10 + Character'Pos (C) - Character'Pos ('0');
            if Places >= 0 then
               Places := Places + 1;
            end if;
         else
            return Bad;
         end if;
      end loop;
      return Sign * V * (case Places is when 1 => 10, when 2 => 1,
                                     when others => 100);
   end Centi_Value;

   function Signed (Centi : Integer) return String is
     ((if Centi >= 0 then "+" else "") & dB_Image (Centi));

   procedure Show is
      R : constant Readings := Meter.Current;
   begin
      Put_Line (dB_Image (R.Level)
                & (if R.A_Weighted then " dBA" else " dBZ") & " ("
                & dB_Image (Meter.Level_dBFS) & " dBFS), max "
                & dB_Image (R.Max) & ", alarm " & dB_Image (R.Threshold)
                & ", cal " & Signed (Meter.Calibration) & " dB");
      Put_Line (Image (Meter.Windows) & " levels, " & Image (R.Chimes)
                & " chimes, "
                & (case R.State is
                     when Settling  => "settling",
                     when Listening => "listening",
                     when Chiming   => "chiming",
                     when Quiet     => "no signal"));
   end Show;

   procedure Meter_Command (Args : Arguments) is
      What : constant String :=
        (if Count (Args) >= 2 then Arg (Args, 2) else "");
      V    : constant Integer :=
        (if Count (Args) >= 3 then Centi_Value (Arg (Args, 3)) else Bad);
   begin
      if What = "" then
         Show;
      elsif What = "alarm" and then V in 3_000 .. 12_000 then
         Meter.Set_Threshold (V);
         Show;
      elsif What = "cal" and then V in -2_000 .. 2_000 then
         Meter.Set_Calibration (V);
         Show;
      elsif What = "max" then
         Meter.Reset_Max;
         Show;
      elsif What = "a" or else What = "z" then
         Meter.Set_A_Weighting (What = "a");
         Show;
      else
         Show_Usage ("meter");
      end if;
   end Meter_Command;

   procedure Chime_Command (Args : Arguments) is
      pragma Unreferenced (Args);
   begin
      if not Audio_Port.Speaker_Open then
         Put_Line ("chime: no speaker");
      else
         Meter.Chime;
         Put_Line ("E6, C6");
      end if;
   end Chime_Command;

   procedure Audio_Command (Args : Arguments) is
      pragma Unreferenced (Args);
      Half_Us : constant Natural :=
        Audio_Port.Half_Samples * 1_000_000 / Audio_Port.Sample_Rate;
   begin
      Put_Line ("mic:     " & (if Audio_Port.Microphone_Open
                               then Audio_Port.Microphone_Name
                               else "not open"));
      Put_Line ("         " & Image (Audio_Port.Microphone_Halves)
                & " halves, " & Image (Audio_Port.Microphone_Lost)
                & " lost");
      Put_Line ("speaker: " & (if Audio_Port.Speaker_Open
                               then Audio_Port.Speaker_Name
                               else "not open"));
      Put_Line ("         " & Image (Audio_Port.Speaker_Halves)
                & " halves, " & Image (Audio_Port.Speaker_Lost)
                & " lost");
      Put_Line ("work:    " & Image (Meter.Last_Work_Us) & " us, at most "
                & Image (Meter.Max_Work_Us) & " us, of a "
                & Image (Half_Us) & " us half ("
                & Image (Meter.Max_Work_Us * 100 / Half_Us) & " %)");
   end Audio_Command;

   procedure Register is
      procedure Add (Name, Usage : String; Run : not null Handler) is
         Stat : Keel.Status;
      begin
         Console_Shell.Register (Name, Usage, Run, Stat);
         pragma Assert (Stat = Keel.Ok);
      end Add;
   begin
      Add ("meter", "meter [alarm DB|cal DB|max|a|z]",
           Meter_Command'Access);
      Add ("chime", "chime", Chime_Command'Access);
      Add ("audio", "audio", Audio_Command'Access);
   end Register;
end Meter_Commands;
