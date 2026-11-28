--  SPDX-License-Identifier: Apache-2.0
with Audio_Port;           use Audio_Port;
with Keel.Audio;           use Keel.Audio;
with Keel.Audio.CIC;
with Keel.Audio.Level;     use Keel.Audio.Level;
with Keel.Audio.Tone;      use Keel.Audio.Tone;
with Keel.Audio.Weighting; use Keel.Audio.Weighting;
with Keel.Time;            use Keel.Time;
with Keel.Time.Bare;

package body Meter is
   use Dashboard;

   Window_Samples : constant := 6_000;  --  125 ms at 48 kHz
   Settle_Windows : constant := 4;      --  half a second
   Hold_Windows   : constant := 2;      --  deaf after a chime
   Second_After   : constant := 7_200;  --  C6 150 ms after E6
   Full_Scale_SPL : constant := 12_000; --  0 dBFS is 120 dB SPL
   No_Signal      : constant := -12_000;

   Decimator : CIC.Filter;
   Weights   : Weighting.Filter;
   Meter_1   : Keel.Audio.Level.Meter;
   Shown     : Readings;
   Cal       : Integer := 0;
   Last_dBFS : Integer := Centi_dBFS'First;
   Counted   : Natural := 0;
   Deaf      : Natural := 0;       --  windows still to ignore

   High, Low : Voice;              --  E6 and C6
   Low_In    : Natural := 0;       --  samples until C6 starts

   Work_Last, Work_Max : Natural := 0;

   Bits   : PDM_Half;
   Frames : Frame_Half;

   function Current return Readings is (Shown);
   function Level return Integer is (Shown.Level);
   function Level_dBFS return Integer is (Last_dBFS);
   function Calibration return Integer is (Cal);
   function Windows return Natural is (Counted);
   function Last_Work_Us return Natural is (Work_Last);
   function Max_Work_Us return Natural is (Work_Max);
   function Chiming return Boolean is
     (Sounding (High) or else Sounding (Low) or else Low_In > 0);

   procedure Set_Threshold (Centi : Integer) is
   begin
      Shown.Threshold := Centi;
   end Set_Threshold;

   procedure Set_Calibration (Centi : Integer) is
   begin
      Cal := Centi;
   end Set_Calibration;

   procedure Set_A_Weighting (On : Boolean) is
   begin
      Reset (Weights, (if On then A else Z));
      Shown.A_Weighted := On;
   end Set_A_Weighting;

   procedure Reset_Max is
   begin
      Shown.Max := 0;
   end Reset_Max;

   procedure Start (Mic, Speaker : out Status) is
   begin
      CIC.Reset (Decimator);
      Reset (Weights, A);
      Reset (Meter_1, Window_Samples);
      Silence (High);
      Silence (Low);
      Open (Mic, Speaker);
   end Start;

   procedure Chime is
      Fs : constant Rate := Sample_Rate;
   begin
      Strike (High, Step_For (1_319, Fs), 12_000, 13);
      Silence (Low);
      Low_In := Second_After;
      Shown.Chimes := Shown.Chimes + 1;
   end Chime;

   --  A level for the last 125 ms
   procedure New_Window (Mean : Power) is
   begin
      Counted := Counted + 1;
      Last_dBFS := dBFS (Mean);
      if Counted <= Settle_Windows then
         Shown.State := Settling;
         return;
      end if;
      Record_Level (Shown, Last_dBFS + Full_Scale_SPL + Cal);
      if Chiming then
         Shown.State := Chiming;
         Deaf := Hold_Windows;
      elsif Deaf > 0 then
         Deaf := Deaf - 1;
      elsif Last_dBFS < No_Signal then
         Shown.State := Quiet;
      else
         Shown.State := Listening;
         Shown.Max := Integer'Max (Shown.Max, Shown.Level);
         if Shown.Level >= Shown.Threshold then
            Chime;
            Shown.State := Chiming;
         end if;
      end if;
   end New_Window;

   --  CIC, weighting and level, for a half's 1 024 samples
   procedure Take_In is
      Whole : Boolean;
      Y, Z  : Sample;
      Done  : Boolean;
      Mean  : Power;
   begin
      Listen (Bits, Whole);
      for I in Natural range 0 .. Half_Samples - 1 loop
         CIC.Decimate (Decimator, Bits (2 * I), Bits (2 * I + 1), Y);
         Step (Weights, Y, Z);
         Add (Meter_1, Z, Done, Mean);
         if Done then
            New_Window (Mean);
         end if;
      end loop;
   end Take_In;

   --  The chime's next 1 024 frames, the same on left and right
   procedure Give_Out is
      Whole  : Boolean;
      Y1, Y2 : Sample_16;
      S      : Sample_16;
   begin
      for I in Frames'Range loop
         if Low_In > 0 then
            Low_In := Low_In - 1;
            if Low_In = 0 then
               Strike (Low, Step_For (1_047, Sample_Rate), 12_000, 13);
            end if;
         end if;
         Next (High, Y1);
         Next (Low, Y2);
         S := Mix (Y1, Y2);
         Frames (I) := Pack (S, S);
      end loop;
      Play (Frames, Whole);
   end Give_Out;

   procedure Poll is
      Start_At : constant Keel.Time.Time := Keel.Time.Bare.Clock;
      Worked   : Boolean := False;
   begin
      if Microphone_Open and then Heard then
         Take_In;
         Worked := True;
      end if;
      if Speaker_Open and then Wants then
         Give_Out;
         Worked := True;
      end if;
      if Worked then
         Work_Last := Natural (Time_Span'Min
           (Time_Span'(Keel.Time.Bare.Clock - Start_At),
            Time_Span (Natural'Last)));
         Work_Max := Natural'Max (Work_Max, Work_Last);
      end if;
   end Poll;
end Meter;
