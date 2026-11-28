--  SPDX-License-Identifier: Apache-2.0
--  Vol 2 Chapter 4 on the host: the two PIO programs' words against
--  pioasm's (pioasm/*.pio, Adafruit adafruit_pioasm 1.3.8); the I2S
--  program run cycle by cycle (Sim_Audio) and its pins read back by
--  a separate I2S decoder; the PDM program against a model of the
--  microphone's timing; the CIC filter against the direct FIR it
--  stands for; a 1 kHz tone from a sigma-delta modulator measured in
--  dBFS; A-weighting against IEC 61672-1's formula; the decibel
--  table; the ping-pong cursor; and the chime.
with Ada.Text_IO;      use Ada.Text_IO;
with Ada.Command_Line;
with Ada.Numerics;     use Ada.Numerics;
with Ada.Numerics.Long_Elementary_Functions;
use Ada.Numerics.Long_Elementary_Functions;
with Keel.Audio;       use Keel.Audio;
with Keel.Audio.CIC;
with Keel.Audio.Level;
with Keel.Audio.Tone;
with Keel.Audio.Weighting;
with Keel.DMA.Ping_Pong; use Keel.DMA.Ping_Pong;
with Keel.PIO;         use Keel.PIO;
with Keel.PIO.I2S_Out_Program;
with Keel.PIO.PDM_In_Program;
with Sim_Audio;        use Sim_Audio;

procedure Audio_Host is
   package I2S renames Keel.PIO.I2S_Out_Program;
   package PDM renames Keel.PIO.PDM_In_Program;
   package LF_IO is new Ada.Text_IO.Float_IO (Long_Float);

   Failures : Natural := 0;

   procedure Check (Name : String; OK : Boolean) is
   begin
      Put_Line ((if OK then "ok:   " else "FAIL: ") & Name);
      if not OK then
         Failures := Failures + 1;
      end if;
   end Check;

   function Img (X : Long_Float; Aft : Natural := 2) return String is
      S : String (1 .. 20);
   begin
      LF_IO.Put (S, X, Aft => Aft, Exp => 0);
      for I in S'Range loop
         if S (I) /= ' ' then
            return S (I .. S'Last);
         end if;
      end loop;
      return S;
   end Img;

   Hex_Digits : constant String := "0123456789ABCDEF";

   function Hex (V : Instruction) return String is
      S : String (1 .. 4);
      N : Natural := Natural (V);
   begin
      for I in reverse S'Range loop
         S (I) := Hex_Digits (N mod 16 + 1);
         N := N / 16;
      end loop;
      return S;
   end Hex;

   function Same (P : Program; Words : Instruction_Array) return Boolean
   is
   begin
      for I in P.Code'Range loop
         Put (" " & Hex (P.Code (I)));
         if P.Code (I) /= Words (I) then
            New_Line;
            Put_Line ("  slot" & I'Image & ": pioasm " & Hex (Words (I)));
            return False;
         end if;
      end loop;
      New_Line;
      return P.Last = Words'Last;
   end Same;

   --  A small LCG, so that every run sees the same "random" bits
   Seed : Long_Long_Integer := 12_345;
   function Random_Bit return Boolean is
   begin
      Seed := (Seed * 1_103_515_245 + 12_345) mod 2**31;
      return Seed / 2**16 mod 2 = 1;
   end Random_Bit;

   --  From pioasm, for pioasm/i2s_out.pio and pioasm/pdm_in.pio
   I2S_Words : constant Instruction_Array :=
     [16#6001#, 16#0840#, 16#7001#, 16#F82E#,
      16#7001#, 16#1844#, 16#6001#, 16#E82E#];
   PDM_Words : constant Instruction_Array := [16#A042#, 16#5001#];

   Sys_Clock : constant := 150_000_000;

   ------------------------------------------------------------------
   procedure Test_Words is
   begin
      Put ("i2s_out:");
      Check ("I2S program = pioasm", Same (I2S.Code, I2S_Words));
      Put ("pdm_in: ");
      Check ("PDM program = pioasm", Same (PDM.Code, PDM_Words));
   end Test_Words;

   ------------------------------------------------------------------
   --  The I2S program's pins, read back by an I2S receiver: on each
   --  rising edge of BCLK it reads SD and WS; a sample's top bit is
   --  the edge after the one where WS first shows its new level.
   procedure Test_I2S is
      Frames_N : constant := 64;
      Input    : Word_Array (1 .. Frames_N);
      Lefts, Rights : array (1 .. Frames_N) of Sample_16;
      Log      : Trace (0 .. Frames_N * 64 + 200);
      Stalled  : Boolean;
      Got_L, Got_R : array (1 .. Frames_N + 1) of Sample_16 :=
        [others => 0];
      NL, NR   : Natural := 0;
      Edges    : Natural := 0;
      Steady   : Boolean := True;
      Even     : Boolean := True;
      WS_Prev  : Natural := 0;
      Bits_Left : Natural := 0;
      Into_Right : Boolean := False;
      Acc      : Integer := 0;
      Last_Edge : Integer := -1;
      WS_Edges : Natural := 0;
      WS_Rise  : Integer := -1;
      Period_OK : Boolean := True;
      D        : constant Divider :=
        Divider_For (Sys_Clock, Bit_Clock (48_000) * I2S.Cycles_Per_Bit);

      function BCLK (C : Natural) return Natural is (Log (C).Side mod 2);
      function WS (C : Natural) return Natural is (Log (C).Side / 2);

      function To_16 (V : Integer) return Sample_16 is
        (Sample_16 (if V >= 2**15 then V - 2**16 else V));
   begin
      for K in Input'Range loop
         Lefts (K) := Sample_16 ((K * 7_919) mod 65_536 - 32_768);
         Rights (K) := Sample_16 (32_767 - (K * 4_001) mod 65_536);
         Input (K) := Word (Pack (Lefts (K), Rights (K)));
      end loop;
      Run (I2S.Code, Input, Log, Stalled, Forced => True,
           First => I2S.Asm.Jmp (I2S.Entry_Slot, Side => I2S.Left_High));
      Check ("I2S: the machine stalls once the frames run out", Stalled);

      for C in 1 .. Log'Last loop
         if BCLK (C) = 1 and then BCLK (C - 1) = 0 then
            --  The receiver's edge: SD and WS held across it
            if Log (C).Data /= Log (C - 1).Data
              or else WS (C) /= WS (C - 1)
            then
               Steady := False;
            end if;
            if Last_Edge >= 0 and then C - Last_Edge /= 2 then
               Even := False;
            end if;
            Last_Edge := C;
            Edges := Edges + 1;
            if Bits_Left > 0 then
               Acc := Acc * 2 + Boolean'Pos (Log (C).Data);
               Bits_Left := Bits_Left - 1;
               if Bits_Left = 0 then
                  if Into_Right then
                     NR := NR + 1;
                     Got_R (NR) := To_16 (Acc);
                  else
                     NL := NL + 1;
                     Got_L (NL) := To_16 (Acc);
                  end if;
               end if;
            end if;
            if WS (C) /= WS_Prev then
               --  The next edge has the new sample's top bit
               Into_Right := WS (C) = 1;
               Bits_Left := 16;
               Acc := 0;
               WS_Edges := WS_Edges + 1;
               if WS (C) = 1 then
                  if WS_Rise >= 0 and then C - WS_Rise /= 64 then
                     Period_OK := False;
                  end if;
                  WS_Rise := C;
               end if;
            end if;
            WS_Prev := WS (C);
         end if;
      end loop;
      Check ("I2S: SD and WS steady across every rising edge of BCLK",
             Steady);
      Check ("I2S: BCLK rises every 2 cycles, a 50 % duty", Even);
      Check ("I2S: WS has a period of 32 bit clocks", Period_OK);
      Put_Line ("  divider" & D.Int'Image & " +" & D.Frac'Image
                & "/256: BCLK "
                & Img (Long_Float (Sys_Clock) * 256.0
                         / Long_Float (D.Int * 256 + D.Frac)
                         / 2.0 / 1.0E6, 6)
                & " MHz, WS "
                & Img (Long_Float (Sys_Clock) * 256.0
                         / Long_Float (D.Int * 256 + D.Frac)
                         / 64.0, 3)
                & " Hz");
      Check ("I2S: 48 kHz exactly from 150 MHz",
             Long_Long_Integer (D.Int) * 256 + Long_Long_Integer (D.Frac)
             = Long_Long_Integer (Sys_Clock) * 256 / 3_072_000);
      --  The decoder needs one WS edge to find its place: the first
      --  right sample is whole, the first left one is not seen
      Check ("I2S: every right sample decoded" & NR'Image,
             NR = Frames_N
             and then (for all K in 1 .. NR => Got_R (K) = Rights (K)));
      Check ("I2S: every left sample after the first decoded" & NL'Image,
             NL = Frames_N - 1
             and then
               (for all K in 1 .. NL => Got_L (K) = Lefts (K + 1)));
   end Test_I2S;

   ------------------------------------------------------------------
   --  The PDM program against the microphone's timing. With its
   --  select pin low the MP34DT01-M drives DAT while CLK is low and
   --  lets go within 16 ns of CLK rising (Table 5, Table 7); it gives
   --  no latest time for a bit to be valid, so the model takes one,
   --  Valid_ns after CLK falls, and the test finds the largest the
   --  program allows. IN takes the pin through a two-flop
   --  synchronizer: the level two system clocks before its cycle.
   procedure Test_PDM is
      Words_N : constant := 16;
      Log     : Trace (0 .. Words_N * 32 * 2);
      Stalled : Boolean;
      Bits    : array (1 .. Words_N * 32) of Boolean;
      D       : constant Divider :=
        Divider_For (Sys_Clock, PDM_Clock (48_000) * PDM.Cycles_Per_Bit);
      --  A PIO cycle in 1/256 system clocks: 256 * D, exactly
      Cycle_Units : constant Natural := D.Int * 256 + D.Frac;
      Sync_Units  : constant Natural := 2 * 256;
      ns_Per_Unit : constant Long_Float := 1.0E9 / Long_Float (Sys_Clock)
                                           / 256.0;
      Edges_OK : Boolean := True;
      Samples  : Natural := 0;

      --  The words autopush would give if DAT were valid Valid_ns
      --  after CLK falls (else, the model drives the wrong level)
      function Captured_Right (Valid_ns : Long_Float) return Boolean is
         K    : Natural := 0;
         Acc  : Word := 0;
         OK   : Boolean := True;
         Got  : Boolean;
      begin
         for C in 1 .. Log'Last loop
            if Log (C).Samples then
               K := K + 1;
               declare
                  --  CLK fell at the start of cycle C - 1 and rises at
                  --  the start of C; IN sees the pin Sync_Units before
                  At_Units : constant Long_Float :=
                    Long_Float (Cycle_Units - Sync_Units);
               begin
                  Got := (if At_Units * ns_Per_Unit >= Valid_ns
                          then Bits (K) else not Bits (K));
               end;
               Acc := Acc * 2 + Boolean'Pos (Got);
               if K mod 32 = 0 then
                  declare
                     Want : Word := 0;
                  begin
                     for J in K - 31 .. K loop
                        Want := Want * 2 + Boolean'Pos (Bits (J));
                     end loop;
                     OK := OK and then Acc = Want;
                  end;
                  Acc := 0;
               end if;
            end if;
         end loop;
         return OK and then K = Bits'Length;
      end Captured_Right;

      Margin_ns : constant Long_Float :=
        Long_Float (Cycle_Units - Sync_Units) * ns_Per_Unit;
   begin
      for B of Bits loop
         B := Random_Bit;
      end loop;
      Run (PDM.Code, [1 .. 0 => 0], Log, Stalled);
      for C in 1 .. Log'Last loop
         if Log (C).Samples then
            Samples := Samples + 1;
            --  IN runs as CLK rises: high now, low the cycle before
            Edges_OK := Edges_OK and then Log (C).Side = 1
                        and then Log (C - 1).Side = 0;
         end if;
      end loop;
      Check ("PDM: IN runs in the cycle CLK rises, every 2 cycles",
             Edges_OK and then Samples = Bits'Length);
      Put_Line ("  divider" & D.Int'Image & " +" & D.Frac'Image
                & "/256: CLK "
                & Img (Long_Float (Sys_Clock) * 256.0
                         / Long_Float (Cycle_Units) / 2.0 / 1.0E6, 6)
                & " MHz, 50 % duty; a bit must be valid "
                & Img (Margin_ns, 1) & " ns after CLK falls");
      Check ("PDM: 3.072 MHz exactly, inside 1 to 3.25 MHz",
             Long_Long_Integer (Sys_Clock) * 256
               mod Long_Long_Integer (PDM_Clock (48_000) * 2) = 0);
      Check ("PDM: words right with DAT valid 18 ns after CLK falls",
             Captured_Right (18.0));
      Check ("PDM: and at 140 ns", Captured_Right (140.0));
      Check ("PDM: but not at 155 ns (the model can fail)",
             not Captured_Right (155.0));
   end Test_PDM;

   ------------------------------------------------------------------
   --  The CIC filter is the FIR whose taps are four 64-tap boxcars
   --  convolved: the same numbers, exactly, from the first sample
   procedure Test_CIC is
      Out_N : constant := 300;
      R     : constant := 64;
      Taps  : constant := 4 * (R - 1) + 1;
      type Tap_Array is array (0 .. Taps - 1) of Long_Long_Integer;
      H     : Tap_Array := [others => 0];
      Bits  : array (0 .. Out_N * R - 1) of Boolean;
      F     : Keel.Audio.CIC.Filter;
      Y     : Sample;
      Exact : Boolean := True;

      function Word_At (First : Natural) return Bits_32 is
         W : Bits_32 := 0;
      begin
         for I in First .. First + 31 loop
            W := W * 2 + Boolean'Pos (Bits (I));
         end loop;
         return W;
      end Word_At;

      procedure Constant_Input (Bit : Boolean; Want : Sample;
                                Name : String) is
         Got : Sample := 0;
         W   : constant Bits_32 :=
           (if Bit then Bits_32'Last else 0);
      begin
         Keel.Audio.CIC.Reset (F);
         for N in 1 .. 8 loop
            Keel.Audio.CIC.Decimate (F, W, W, Got);
         end loop;
         Check ("CIC: " & Name, Got = Want);
      end Constant_Input;
   begin
      declare
         Box : constant Tap_Array := [0 .. R - 1 => 1, others => 0];
         Tmp : Tap_Array;
      begin
         H := Box;
         for Stage in 2 .. 4 loop
            Tmp := [others => 0];
            for I in H'Range loop
               for J in 0 .. R - 1 loop
                  if I + J <= Taps - 1 then
                     Tmp (I + J) := Tmp (I + J) + H (I);
                  end if;
               end loop;
            end loop;
            H := Tmp;
         end loop;
      end;
      for B of Bits loop
         B := Random_Bit;
      end loop;
      Keel.Audio.CIC.Reset (F);
      for M in 0 .. Out_N - 1 loop
         Keel.Audio.CIC.Decimate
           (F, Word_At (M * R), Word_At (M * R + 32), Y);
         declare
            Last : constant Natural := M * R + R - 1;
            Sum  : Long_Long_Integer := 0;
         begin
            for K in H'Range loop
               if Last >= K and then Bits (Last - K) then
                  Sum := Sum + H (K);
               end if;
            end loop;
            Sum := Long_Long_Integer'Min (Sum - 2**23, 2**23 - 1);
            if Long_Long_Integer (Y) /= Sum then
               Exact := False;
            end if;
         end;
      end loop;
      Check ("CIC: =" & Out_N'Image & " outputs of the direct 253-tap FIR",
             Exact);
      Constant_Input (True, Sample'Last, "all 1s: the top");
      Constant_Input (False, Sample'First, "all 0s: the bottom");
      declare
         Got : Sample := 1;
         W   : constant Bits_32 := 16#5555_5555#;
      begin
         Keel.Audio.CIC.Reset (F);
         for N in 1 .. 8 loop
            Keel.Audio.CIC.Decimate (F, W, W, Got);
         end loop;
         Check ("CIC: 0101...: the middle, 0", Got = 0);
      end;
   end Test_CIC;

   ------------------------------------------------------------------
   --  A second-order sigma-delta modulator: a model PDM microphone
   type Modulator is record
      V1, V2 : Long_Float := 0.0;
      Out_1  : Boolean := False;
   end record;

   function Bit (M : in out Modulator; X : Long_Float) return Boolean is
      Y : constant Long_Float := (if M.Out_1 then 1.0 else -1.0);
   begin
      M.V1 := M.V1 + X - Y;
      M.V2 := M.V2 + M.V1 - Y;
      M.Out_1 := M.V2 >= 0.0;
      return M.Out_1;
   end Bit;

   --  The level, in dBFS, of a tone at Hz and Amplitude (1.0 the
   --  modulator's full scale) after the CIC filter and Curve, over
   --  the fourth 125 ms window
   function Chain_dBFS
     (Hz : Long_Float; Amplitude : Long_Float;
      Curve : Keel.Audio.Weighting.Curve) return Long_Float
   is
      Fs_In : constant Long_Float := 3_072_000.0;
      Mod_1 : Modulator;
      C     : Keel.Audio.CIC.Filter;
      W     : Keel.Audio.Weighting.Filter;
      M     : Keel.Audio.Level.Meter;
      N     : Natural := 0;
      Done  : Boolean;
      Mean  : Keel.Audio.Level.Power;
      Y, Z  : Sample;
      Windows : Natural := 0;
      Result  : Long_Float := 0.0;

      function Next_Word return Bits_32 is
         B : Bits_32 := 0;
      begin
         for I in 1 .. 32 loop
            B := B * 2 + Boolean'Pos
              (Bit (Mod_1, Amplitude
                     * Sin (2.0 * Pi * Hz * Long_Float (N) / Fs_In)));
            N := N + 1;
         end loop;
         return B;
      end Next_Word;
   begin
      Keel.Audio.CIC.Reset (C);
      Keel.Audio.Weighting.Reset (W, Curve);
      Keel.Audio.Level.Reset (M, 6_000);
      loop
         declare
            First  : constant Bits_32 := Next_Word;
            Second : constant Bits_32 := Next_Word;
         begin
            Keel.Audio.CIC.Decimate (C, First, Second, Y);
         end;
         Keel.Audio.Weighting.Step (W, Y, Z);
         Keel.Audio.Level.Add (M, Z, Done, Mean);
         if Done then
            Windows := Windows + 1;
            if Windows = 4 then
               Result := Long_Float (Keel.Audio.Level.dBFS (Mean)) / 100.0;
               exit;
            end if;
         end if;
      end loop;
      return Result;
   end Chain_dBFS;

   procedure Test_Tone_Level is
      use Keel.Audio.Weighting;
      A_1k   : constant Long_Float := Chain_dBFS (1_000.0, 0.5, A);
      Z_1k   : constant Long_Float := Chain_dBFS (1_000.0, 0.5, Z);
      Quiet  : constant Long_Float := Chain_dBFS (1_000.0, 0.0, A);
      Small  : constant Long_Float := Chain_dBFS (1_000.0, 0.005, A);
      Want   : constant Long_Float := 20.0 * Log (0.5, 10.0);
   begin
      Put_Line ("  1 kHz at half scale: " & Img (A_1k) & " dBFS(A), "
                & Img (Z_1k) & " dBFS(Z), want " & Img (Want));
      Check ("chain: 1 kHz half scale within 0.05 dB, A and Z",
             abs (A_1k - Want) <= 0.05 and then abs (Z_1k - Want) <= 0.05);
      Put_Line ("  1 kHz at -46 dBFS: " & Img (Small)
                & " dBFS(A); no input: " & Img (Quiet) & " dBFS(A)");
      Check ("chain: -46 dBFS within 0.1 dB",
             abs (Small - 20.0 * Log (0.005, 10.0)) <= 0.1);
      --  The MP34DT01-M's own noise is 61 dB below -26 dBFS
      Check ("chain: its own noise far below the mic's -87 dBFS",
             Quiet < -100.0);
   end Test_Tone_Level;

   ------------------------------------------------------------------
   --  A-weighting against IEC 61672-1's formula (its equations E.1
   --  to E.6), normalised to 0 dB at 1 kHz
   function IEC_A (F : Long_Float) return Long_Float is
      F1 : constant := 20.598_997;
      F2 : constant := 107.652_65;
      F3 : constant := 737.862_23;
      F4 : constant := 12_194.217;
      function Raw (F : Long_Float) return Long_Float is
        (20.0 * Log (F4**2 * F**4
                     / ((F**2 + F1**2) * Sqrt (F**2 + F2**2)
                        * Sqrt (F**2 + F3**2) * (F**2 + F4**2)), 10.0));
   begin
      return Raw (F) - Raw (1_000.0);
   end IEC_A;

   --  The filter's gain at Hz: a tone of 2**21 for two seconds, the
   --  RMS of the last one against the input's
   function Gain_dB (Hz : Long_Float) return Long_Float is
      W : Keel.Audio.Weighting.Filter;
      Y : Sample;
      In_Sum, Out_Sum : Long_Float := 0.0;
   begin
      Keel.Audio.Weighting.Reset (W, Keel.Audio.Weighting.A);
      for N in 0 .. 2 * 48_000 - 1 loop
         declare
            X : constant Long_Float :=
              2.0**21 * Sin (2.0 * Pi * Hz * Long_Float (N) / 48_000.0);
         begin
            Keel.Audio.Weighting.Step (W, Sample (X), Y);
            if N >= 48_000 then
               In_Sum := In_Sum + Long_Float (Sample (X))**2;
               Out_Sum := Out_Sum + Long_Float (Y)**2;
            end if;
         end;
      end loop;
      return 10.0 * Log (Out_Sum / In_Sum, 10.0);
   end Gain_dB;

   --  The CIC filter's droop at Hz: (sin (pi f R / Fin) /
   --  (R sin (pi f / Fin)))**4
   function CIC_dB (Hz : Long_Float) return Long_Float is
      X : constant Long_Float := Pi * Hz / 3_072_000.0;
   begin
      return 80.0 * Log (abs (Sin (64.0 * X) / (64.0 * Sin (X))), 10.0);
   end CIC_dB;

   procedure Test_Weighting is
      Freqs : constant array (Positive range <>) of Long_Float :=
        [10.0, 31.5, 63.0, 125.0, 250.0, 500.0, 1_000.0, 2_000.0,
         3_150.0, 4_000.0, 5_000.0, 8_000.0, 10_000.0, 16_000.0];
      Worst, Worst_Alone : Long_Float := 0.0;
   begin
      Put_Line ("  Hz      IEC A    filter   error   with CIC");
      for F of Freqs loop
         declare
            G   : constant Long_Float := Gain_dB (F);
            Err : constant Long_Float := G - IEC_A (F);
            Tot : constant Long_Float := Err + CIC_dB (F);
         begin
            Put_Line ("  " & Img (F, 1) & "  " & Img (IEC_A (F))
                      & "  " & Img (G) & "  " & Img (Err)
                      & "  " & Img (Tot));
            if F <= 5_000.0 then
               Worst_Alone := Long_Float'Max (Worst_Alone, abs Err);
            end if;
            if F <= 3_150.0 then
               Worst := Long_Float'Max (Worst, abs Tot);
            end if;
         end;
      end loop;
      Check ("A-weighting: within 0.15 dB of IEC 61672-1 from 10 Hz "
             & "to 5 kHz (worst " & Img (Worst_Alone) & ")",
             Worst_Alone <= 0.15);
      Check ("with the CIC's droop: within 0.3 dB to 3.15 kHz (worst "
             & Img (Worst) & ")", Worst <= 0.3);
   end Test_Weighting;

   ------------------------------------------------------------------
   procedure Test_Decibels is
      use Keel.Audio.Level;
      Worst : Long_Float := 0.0;
      P     : Long_Float := 2.0;
   begin
      while P <= 2.0**46 loop
         declare
            Q    : constant Power := Power (Long_Float'Floor (P));
            Want : constant Long_Float := 1_000.0 * Log (Long_Float (Q), 10.0);
         begin
            Worst := Long_Float'Max
              (Worst, abs (Long_Float (Centi_dB (Q)) - Want));
         end;
         P := P * 1.003_7;
      end loop;
      Put_Line ("  worst error " & Img (Worst / 100.0, 4) & " dB");
      Check ("Centi_dB: within 0.02 dB of 10 log10 P, P = 2 .. 2**46",
             Worst <= 2.0);
      Check ("dBFS (Full_Scale) = 0", dBFS (Full_Scale) = 0);
      Check ("Centi_dB (0) = Centi_dB (1) = 0",
             Centi_dB (0) = 0 and then Centi_dB (1) = 0);
   end Test_Decibels;

   ------------------------------------------------------------------
   --  The ping-pong cursor against a model DMA that finishes a half
   --  every 10 ticks, and a program that takes 4 ticks to copy one,
   --  but is late now and then
   procedure Test_Ping_Pong is
      C      : Cursor;
      Rounds : Natural := 0;
      Tick   : Natural := 0;
      Kept   : Boolean;
      Taken, Torn : Natural := 0;
      Halves_Right : Boolean := True;

      procedure Advance (Ticks : Natural) is
      begin
         for T in 1 .. Ticks loop
            Tick := Tick + 1;
            if Tick mod 10 = 0 then
               Rounds := Rounds + 1;
            end if;
         end loop;
      end Advance;
   begin
      while Rounds < 200 loop
         if Ready (C, Rounds) then
            Catch_Up (C, Rounds);
            --  The half it copies is the one the DMA isn't filling
            Halves_Right := Halves_Right
              and then Half_Of (C.Next) /= Half_Of (Rounds);
            --  Late at rounds 50 and 120 (12 ticks), else 4
            Advance (if C.Next in 50 | 120 then 12 else 4);
            Finish (C, Rounds, Kept);
            Taken := Taken + 1;
            if not Kept then
               Torn := Torn + 1;
            end if;
         else
            Advance (1);
         end if;
         --  A long stall at round 150: three halves go by
         if Rounds = 150 and then Tick mod 10 = 5 then
            Advance (30);
         end if;
      end loop;
      Put_Line ("  taken" & Taken'Image & ", torn" & Torn'Image
                & ", lost" & C.Lost'Image);
      Check ("ping-pong: copies the half the DMA isn't filling",
             Halves_Right);
      Check ("ping-pong: the two late copies torn", Torn = 2);
      Check ("ping-pong: lost counts torn and skipped halves",
             C.Lost = Torn + (C.Next - Taken));
   end Test_Ping_Pong;

   ------------------------------------------------------------------
   procedure Test_Chime is
      use Keel.Audio.Tone;
      V       : Voice;
      Y, Prev : Sample_16 := 0;
      Cross   : Natural := 0;
      Peak_1, Peak_2 : Natural := 0;
      Silent_At : Natural := 0;
   begin
      Strike (V, Step_For (1_319, 48_000), 16_000, 13);
      for N in 1 .. 200_000 loop
         Next (V, Y);
         if N <= 48_000 and then Prev < 0 and then Y >= 0 then
            Cross := Cross + 1;
         end if;
         if N <= 200 then
            Peak_1 := Natural'Max (Peak_1, abs Integer (Y));
         elsif N in 8_192 + 1 .. 8_192 + 200 then
            Peak_2 := Natural'Max (Peak_2, abs Integer (Y));
         end if;
         if Silent_At = 0 and then not Sounding (V) then
            Silent_At := N;
         end if;
         Prev := Y;
      end loop;
      Put_Line ("  E6:" & Cross'Image & " cycles in a second, peak"
                & Peak_1'Image & " then" & Peak_2'Image
                & " after 8192 samples, silent after"
                & Silent_At'Image);
      Check ("chime: E6 is 1319 Hz, within 1 Hz", abs (Cross - 1_319) <= 1);
      Check ("chime: down to 1/e (within 2 %) after 2**13 samples",
             abs (Long_Float (Peak_2) / Long_Float (Peak_1) - Exp (-1.0))
               <= 0.02 * Exp (-1.0));
      --  Each step's loss is rounded down, so the tail is a little
      --  slower than the exponential
      Check ("chime: silent after 2**13 ln 16000 samples, within 2 %",
             abs (Long_Float (Silent_At) - 8_192.0 * Log (16_000.0))
               <= 0.02 * 8_192.0 * Log (16_000.0));
      Check ("Mix saturates",
             Mix (30_000, 30_000) = Sample_16'Last
             and then Mix (-30_000, -30_000) = Sample_16'First
             and then Mix (100, -300) = -200);
      Check ("Pack: left in the top half",
             Pack (1, -1) = 16#0001_FFFF#
             and then Left_Of (16#8000_7FFF#) = Sample_16'First
             and then Right_Of (16#8000_7FFF#) = Sample_16'Last);
   end Test_Chime;

begin
   Test_Words;
   Test_I2S;
   Test_PDM;
   Test_CIC;
   Test_Tone_Level;
   Test_Weighting;
   Test_Decibels;
   Test_Ping_Pong;
   Test_Chime;
   if Failures = 0 then
      Put_Line ("all passed");
   else
      Put_Line (Failures'Image & " failed");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Audio_Host;
