--  SPDX-License-Identifier: Apache-2.0
with Interfaces;              use Interfaces;
with Keel.Bus.I2C;            use Keel.Bus.I2C;
with Keel.Bus.I2C.Fake;
with Keel.Drivers.SHT4x;
with Keel.Drivers.VEML7700;   use Keel.Drivers.VEML7700;
with Keel.Bus.CAN;            use Keel.Bus.CAN;
with Keel.Bus.CAN.Bits;
with Keel.Bus.CAN.Confinement;
with Keel.Drivers.MCP2515;
with Models;
with Keel.USB;                use Keel.USB;
with Keel.USB.Descriptors;    use Keel.USB.Descriptors;
with Keel.USB.Endpoint_Registers;
with Keel.USB.Device.HID;     use Keel.USB.Device.HID;
with Pad_Descriptors;
with Keel.Audio;              use Keel.Audio;
with Keel.Audio.Level;
with Keel.PIO;
with Keel.Clock;              use Keel.Clock;
with Keel.Clock.Chip_Limits;
with Report;                  use Report;

package body Answers_Ch01_04 is
   package SHT is new Keel.Drivers.SHT4x (Keel.Bus.I2C.Fake.Signature);
   package Chip is new Keel.Drivers.MCP2515 (Models.Link, Models.Timer);

   function L (N : Natural) return Long_Long_Integer is
     (Long_Long_Integer (N));

   ------------------------------------------------------------------
   procedure Chapter_1 is
      D : DW_Timing;
      S : ST_Timing;
      Found : Boolean;
      C : Interfaces.Unsigned_8;
   begin
      Say ("== Chapter 1");
      --  Exercise 2: 400 kHz from 125 MHz
      D := Solve_DW (125_000_000, 400_000);
      Say ("ex2: LCNT " & Img (D.LCNT) & ", HCNT " & Img (D.HCNT)
           & ", SPKLEN " & Img (D.SPKLEN) & ", hold " & Img (D.Hold)
           & ", low " & Img (DW_Low (D)) & ", high "
           & Img (DW_High (D)) & " cycles, period "
           & Img (DW_Low (D) + DW_High (D)) & ", needs at least "
           & Img (Period (125_000_000, 400_000)));
      Say ("ex2: SCL " & Img (L (125_000_000 / 1_000)
                              * 1_000_000
                              / L (DW_Low (D) + DW_High (D)) / 1_000)
           & " mHz");
      Check (D.LCNT = 187 and then D.HCNT = 111 and then D.SPKLEN = 7
             and then DW_Low (D) + DW_High (D) = 313,
             "ch1 ex2: LCNT 187, HCNT 111, 313 cycles");
      Check (D.HCNT + 1 > Cycles (125_000_000, 600)
             and then DW_Low (D) + DW_High (D)
                      = Period (125_000_000, 400_000),
             "ch1 ex2: the period line decides HCNT, not the high"
             & " time");
      D := Solve_DW (150_000_000, 400_000);
      Check (D.LCNT = 224 and then D.HCNT = 135,
             "ch1 ex2: 150 MHz gives the chapter's 224 and 135");

      --  Exercise 3: Table 360's 400 kHz at 16 MHz
      S := (PRESC => 1, SCLDEL => 3, SDADEL => 2, SCLH => 3,
            SCLL => 9);
      Say ("ex3: low " & Img (ST_Low (S)) & " cycles, high "
           & Img (ST_High (S)) & " cycles, period with 4 sync "
           & Img (ST_Low (S) + ST_High (S) + 4) & " cycles; needs "
           & Img (Cycles (16_000_000, 1_300)) & " low, "
           & Img (Cycles (16_000_000, 600)) & " high, "
           & Img (Period (16_000_000, 400_000)) & " period");
      Check (not ST_Valid (16_000_000, 400_000, S),
             "ch1 ex3: Keel refuses Table 360's 400 kHz setting");
      Solve_ST (16_000_000, 400_000, S, Found);
      Say ("ex3: Solve_ST at 16 MHz: PRESC " & Img (S.PRESC)
           & ", SCLL " & Img (S.SCLL) & ", SCLH " & Img (S.SCLH)
           & ", found " & Found'Image);

      --  Exercise 6: the CRC of 0xBEEF, a step at a time
      C := 16#FF# xor 16#BE#;
      declare
         Line : String (1 .. 60) := [others => ' '];
         P : Positive := 1;
      begin
         for I in 1 .. 8 loop
            C := SHT.Step (C);
            Line (P .. P + 2) := Hex (L (Natural (C))) & " ";
            P := P + 3;
         end loop;
         Say ("ex6: 0xFF xor 0xBE = 0x41, then " & Line (1 .. P - 1));
         C := C xor 16#EF#;
         Say ("ex6: xor 0xEF = " & Hex (L (Natural (C))));
         P := 1;
         for I in 1 .. 8 loop
            C := SHT.Step (C);
            Line (P .. P + 2) := Hex (L (Natural (C))) & " ";
            P := P + 3;
         end loop;
         Say ("ex6: then " & Line (1 .. P - 1));
      end;
      Check (SHT.Spec_CRC (16#BE#, 16#EF#) = 16#92#
             and then C = 16#92#, "ch1 ex6: CRC of 0xBEEF is 0x92");

      --  Exercise 7: the VEML7700's search at 20 lx. A count is the
      --  light over the resolution, in units of 0.0001 lx.
      declare
         Set : Setting := First;
         N : Count;
         Dec : Decision;
         Tries : Natural := 0;
         Lux : Milli_Lux;
         Valid : Boolean;
      begin
         loop
            N := Count (200_000 / Resolution (Set));
            Tries := Tries + 1;
            Say ("ex7: gain step " & Img (Set.G) & ", IT "
                 & Img (Integration_Ms (Set.IT)) & " ms: count "
                 & Img (N));
            Next (Set, N, Dec);
            exit when Dec = Use_It;
         end loop;
         To_Lux (Set, N, Lux, Valid);
         Say ("ex7: " & Img (Tries) & " integrations, "
              & Img (Lux) & " mlx");
         Check (Tries = 3 and then N = 297,
                "ch1 ex7: three integrations, ending at 297");
      end;
   end Chapter_1;

   ------------------------------------------------------------------
   procedure Chapter_2 is
      A : constant Frame := (Id => Std (16#123#), others => <>);
      B : constant Frame := (Id => Ext (16#048C_0005#), others => <>);
      C : constant Frame :=
        (Id => Std (16#123#), Remote => True, others => <>);
      T : Bit_Timing;
      Found : Boolean;
      Cfg : Chip.Config_Bytes;
   begin
      Say ("== Chapter 2");
      Say ("ex1: B's top 11 bits " & Hex (16#048C_0005# / 2**18, 3)
           & ", low 18 bits " & Img (Integer'(16#048C_0005# mod 2**18)));
      Check (Wins (A, C) and then Wins (C, B) and then Wins (A, B),
             "ch2 ex1: A beats C beats B");

      for Case_No in 1 .. 2 loop
         declare
            Clock : constant Keel.Bus.CAN.Clock_Hz :=
              (if Case_No = 1 then 16_000_000 else 8_000_000);
            Rate : constant Bit_Rate :=
              (if Case_No = 1 then 250_000 else 125_000);
         begin
            Solve (MCP2515_Limits, Clock, Rate,
                   Recommended_Sample_Point, T, Found);
            Cfg := Chip.Config_Of (T);
            Say ("ex2: " & Img (Rate) & " from " & Img (Clock)
                 & ": prescaler " & Img (T.Prescaler) & ", prop "
                 & Img (T.Prop) & ", PS1 " & Img (T.Phase1) & ", PS2 "
                 & Img (T.Phase2) & ", SJW " & Img (T.SJW) & ", "
                 & Img (Quanta (T)) & " tq, sample "
                 & Img (Sample_Point (T)) & ", CNF1-3 "
                 & Hex (L (Natural (Cfg.CNF1))) & " "
                 & Hex (L (Natural (Cfg.CNF2))) & " "
                 & Hex (L (Natural (Cfg.CNF3))));
            Check (Found and then Cfg.CNF1 = 16#41#
                   and then Cfg.CNF2 = 16#BC# and then Cfg.CNF3 = 1,
                   "ch2 ex2: CNF 41 BC 01");
         end;
      end loop;

      Solve (FDCAN_Limits, 24_000_000, 500_000,
             Recommended_Sample_Point, T, Found);
      Say ("ex3: FDCAN 500k from 24 MHz: prescaler "
           & Img (T.Prescaler) & ", " & Img (Quanta (T))
           & " tq, PS1 " & Img (T.Phase1) & ", PS2 " & Img (T.Phase2)
           & ", SJW " & Img (T.SJW) & ", sample "
           & Img (Sample_Point (T)));
      Check (Found and then T.Prescaler = 1 and then Quanta (T) = 48
             and then T.SJW = 6, "ch2 ex3: prescaler 1, 48 tq, SJW 6");
      declare
         T2 : constant Bit_Timing :=
           (Prescaler => 2, Prop => 0, Phase1 => 20, Phase2 => 3,
            SJW => 3);
      begin
         Check (Valid (FDCAN_Limits, T2)
                and then Exact (24_000_000, 500_000, T2)
                and then Sample_Point (T2) = 875,
                "ch2 ex3: prescaler 2, 24 tq, SJW 3 is valid too");
      end;

      --  Exercise 4: identifier 000h, DLC 0, stuffed
      declare
         use Keel.Bus.CAN.Bits;
         F : constant Frame := (Id => Std (0), others => <>);
         Raw : Keel.Bus.CAN.Bits.Frame_Bits;
         Out_Bits : Keel.Bus.CAN.Bits.Frame_Bits;
         Last, Stuffed : Natural;
         Line : String (1 .. 40) := [others => ' '];
      begin
         Unstuffed (F, Raw, Last);
         Stuff (Raw (1 .. 19), Out_Bits, Stuffed);
         for I in 1 .. Stuffed loop
            Line (I) := (if Out_Bits (I) then '1' else '0');
         end loop;
         Say ("ex4: " & Line (1 .. Stuffed) & ", " & Img (Stuffed)
              & " bits");
         Check (Stuffed = 22, "ch2 ex4: 19 bits and 3 stuff bits");
      end;

      --  Exercise 5: TEC 120, two errors, ten good frames
      declare
         use Keel.Bus.CAN.Confinement;
         K : Counters := (TEC => 120, REC => 0);
      begin
         for E in 1 .. 12 loop
            Apply (K, (if E <= 2 then Transmit_Error else Sent));
            Say ("ex5: event " & Img (E) & ": TEC " & Img (K.TEC)
                 & ", " & State (K)'Image);
         end loop;
         Check (K.TEC = 126 and then State (K) = Error_Active,
                "ch2 ex5: TEC 126, error active at the end");
      end;

      Say ("ex6: " & Img (Integer'(500_000 / 127)) & " frames a second; "
           & "telemetry 3 x 127 = 381 bit/s of 125 000");
   end Chapter_2;

   ------------------------------------------------------------------
   procedure Chapter_3 is
      Get : constant Setup_Packet :=
        (To_Host => True, Kind => Keel.USB.Standard, Target => To_Device,
         Raw_To => 0, Request => 6, Value => 16#0302#,
         Index => English, Length => 255);
      B : constant Setup_Bytes := Encode (Get);
      Into : Keel.USB.Byte_Array (0 .. 255);
      Last : Natural;
      Found : Boolean;
   begin
      Say ("== Chapter 3");
      Say ("ex1: " & Hex (L (Natural (B (0)))) & " "
           & Hex (L (Natural (B (1)))) & " " & Hex (L (Natural (B (2))))
           & " " & Hex (L (Natural (B (3)))) & " "
           & Hex (L (Natural (B (4)))) & " " & Hex (L (Natural (B (5))))
           & " " & Hex (L (Natural (B (6)))) & " "
           & Hex (L (Natural (B (7)))));
      Encode_String (Pad_Descriptors.Strings, 2, Into, Last, Found);
      Say ("ex1: string 2 is " & Img (Natural (Into (0))) & " bytes");
      Check (Found and then Into (0) = 30,
             "ch3 ex1: 30 bytes, one packet");

      declare
         Mouse : constant Item_List :=
           [(Interface_Item, Number => 3, Endpoints => 1,
             Class => HID_Class, Subclass => Boot_Subclass,
             Protocol => 2, Name => 0, others => <>),
            (HID_Descriptor, HID_Version => 16#0111#, Country => 0,
             Report_Length => 50),
            (Endpoint_Item, Address => (4, Data_In),
             Transfer => Interrupt, Size => 4, Interval => 10)];
         Old : constant Item_List := Pad_Descriptors.Config;
         Both : constant Item_List (1 .. Old'Length + 3) :=
           Old & Mouse;
      begin
         Say ("ex2/3: configuration " & Img (Total_Length (Old))
              & " bytes, " & Img (Interfaces_In (Old, Old'Last))
              & " interfaces; with a mouse "
              & Img (Total_Length (Both)) & " bytes, "
              & Img (Interfaces_In (Both, Both'Last))
              & " interfaces");
         Check (Total_Length (Old) = 100
                and then Total_Length (Both) = 125
                and then Interfaces_In (Both, Both'Last) = 4
                and then Well_Formed (Both),
                "ch3 ex3: 125 bytes, 4 interfaces, well formed");
      end;

      declare
         use Keel.USB.Endpoint_Registers;
         Old : constant Register :=
           CTR_RX or DTOG_RX or 2#10# * 2**12 or 2#10# * 2**4;
         W : constant Register :=
           Write_For (Old, (RX => Valid, TX => NAK,
                            Clear_CTR_RX => True, Reset_RX => True,
                            others => <>));
         A : constant Register := After (Old, W);
      begin
         Say ("ex6: old " & Hex (L (Natural (Old)), 4) & ", write "
              & Hex (L (Natural (W)), 4) & ", after "
              & Hex (L (Natural (A)), 4) & "; bits 15..12 of the"
              & " write " & Hex (L (Natural (W / 2**12)), 1));
         Check (W / 2**12 = 2#0101# and then RX_Of (A) = Valid
                and then not Is_Set (A, CTR_RX)
                and then not Is_Set (A, DTOG_RX)
                and then TX_Of (A) = NAK,
                "ch3 ex6: 0101, giving VALID, DATA0, CTR clear");
      end;

      declare
         K : Usage;
         Shift, Ok : Boolean;
         Text : constant String := "Hi!";
      begin
         for Ch of Text loop
            Key_For (Ch, K, Shift, Ok);
            declare
               R : Key_Report;
               E : Report_Bytes;
            begin
               R.Mods (Left_Shift) := Shift;
               R.Keys (1) := K;
               E := Encode (R);
               Say ("ex7: '" & Ch & "': " & Hex (L (Natural (E (0))))
                    & " " & Hex (L (Natural (E (1)))) & " "
                    & Hex (L (Natural (E (2))))
                    & " 00 00 00 00 00, then all zeros");
            end;
         end loop;
      end;
   end Chapter_3;

   ------------------------------------------------------------------
   procedure Chapter_4 is
      use Keel.PIO;
      procedure Show (What : String; Rate : Positive) is
         D : constant Keel.PIO.Divider := Divider_For (150_000_000, Rate);
         Exact : constant Boolean :=
           (L (150_000_000) * 256) mod L (Rate) = 0;
      begin
         Say ("ex1/6: " & What & " machine at " & Img (Rate)
              & " Hz: divider " & Img (D.Int) & " + " & Img (D.Frac)
              & "/256, exact " & Exact'Image);
      end Show;
      F : constant Bits_32 := Pack (-2, 3);
   begin
      Say ("== Chapter 4");
      Say ("ex1: BCLK " & Img (Bit_Clock (44_100)) & ", PDM "
           & Img (PDM_Clock (44_100)));
      Show ("I2S", 2 * Bit_Clock (44_100));
      Show ("PDM", 2 * PDM_Clock (44_100));
      Show ("I2S", 2 * Bit_Clock (48_000));
      Show ("PDM", 2 * PDM_Clock (48_000));
      Show ("I2S", 2 * Bit_Clock (96_000));
      Say ("ex2: Pack (-2, 3) = " & Hex (L (Natural (F / 2**16)), 4)
           & Hex (L (Natural (F mod 2**16)), 4));
      Check (F = 16#FFFE_0003#, "ch4 ex2: FFFE0003");

      declare
         use Keel.Audio.Level;
         P : constant Power := 68_230 * 68_230;
      begin
         Say ("ex8: 68 230 held: " & Img (dBFS (P)) & " cdBFS");
         Say ("ex4: -40 dBFS + 120 + 2.5 = 82.5 dB SPL");
      end;

      declare
         Cfg : PLL_Config;
         Found : Boolean;
         Hits : Natural := 0;
      begin
         for K in 1 .. 55 loop
            Solve (Keel.Clock.Chip_Limits.STM32G474_PLL, 16_000_000,
                   Frequency (K * 3_072_000), False, Cfg, Found);
            if Found then
               Hits := Hits + 1;
               Say ("ex9: " & Img (K * 3_072) & " kHz: M "
                    & Img (Ref_Div (Cfg)) & ", N " & Img (Feedback (Cfg))
                    & ", VCO " & Img (Natural (VCO (Cfg)))
                    & ", R " & Img (Post_1 (Cfg)) & " x "
                    & Img (Post_2 (Cfg)) & "; speaker N "
                    & Img (K * 3_072_000 / 1_536_000) & ", mic N "
                    & Img (K * 3_072_000 / 3_072_000));
            end if;
         end loop;
         Check (Hits = 2, "ch4 ex9: two multiples of 3.072 MHz");
      end;
   end Chapter_4;

   procedure Run is
   begin
      Chapter_1;
      Chapter_2;
      Chapter_3;
      Chapter_4;
   end Run;
end Answers_Ch01_04;
