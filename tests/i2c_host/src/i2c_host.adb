--  SPDX-License-Identifier: Apache-2.0
--  Vol 2 Chapter 1 on the host: the clock settings both chips get
--  for the three speeds, the bus clear against a stuck target, a
--  scan, and each driver against a model of its chip on
--  Keel.Bus.I2C.Fake. The BME280 arithmetic is checked against the
--  datasheet's double-precision formulas and against Max Reznik's
--  bme280 crate, which runs on the same fake through keel_adl_compat.
with Ada.Text_IO;            use Ada.Text_IO;
with Interfaces;             use Interfaces;
with BME280;
with BME280.I2C_Sensors;
with Keel;
with Keel.ADL_Compat.I2C;
with Keel.Bus.I2C;           use Keel.Bus.I2C;
with Keel.Bus.I2C.Clear;
with Keel.Bus.I2C.Fake;
with Keel.Bus.I2C.Registers;
with Keel.Drivers;           use Keel.Drivers;
with Keel.Drivers.BME280.I2C;
with Keel.Drivers.INA219;
with Keel.Drivers.SHT4x;
with Keel.Drivers.SSD1306;
with Keel.Drivers.VEML7700;  use Keel.Drivers.VEML7700;
use type Keel.Status;
with Keel.Drivers.VEML7700.I2C;
with Models;

procedure I2C_Host is
   package Fake renames Keel.Bus.I2C.Fake;
   package Sig renames Fake.Signature;
   package Regs is new Keel.Bus.I2C.Registers (Sig);
   package KB renames Keel.Drivers.BME280;
   package Weather is new Keel.Drivers.BME280.I2C (Sig);
   package Humid is new Keel.Drivers.SHT4x (Sig);
   package Light is new Keel.Drivers.VEML7700.I2C (Sig);
   package OLED is new Keel.Drivers.SSD1306 (Sig);
   package Power is new Keel.Drivers.INA219
     (Fake.Controller, Regs.Read_Word, Regs.Write_Word);
   package Adapter is new Keel.ADL_Compat.I2C (Sig);
   procedure Clear_Bus is new Keel.Bus.I2C.Clear
     (Fake.Pull_SCL, Fake.Pull_SDA, Fake.SCL_High, Fake.SDA_High,
      Fake.Wait_Half);

   Failures : Natural := 0;
   Hex      : constant String := "0123456789ABCDEF";
   type Clock_List is array (Positive range <>) of Clock_Hz;
   type Address_List is array (Positive range <>) of Device_Address;
   type Light_List is array (Positive range <>) of Long_Long_Integer;

   procedure Check (Name : String; OK : Boolean) is
   begin
      Put_Line ((if OK then "ok: " else "FAIL: ") & Name);
      if not OK then
         Failures := Failures + 1;
      end if;
   end Check;

   function Image (N : Long_Long_Integer) return String is
      S : constant String := N'Image;
   begin
      return (if N < 0 then S else S (S'First + 1 .. S'Last));
   end Image;

   function Image (N : Integer) return String is
     (Image (Long_Long_Integer (N)));

   function Pad (S : String; Width : Positive) return String is
     (if S'Length >= Width then S else [1 .. Width - S'Length => ' '] & S);

   --  N hundredths as "12.34"; Places digits after the point
   function Fixed (N : Long_Long_Integer; Scale : Positive := 100)
     return String
   is
      A    : constant Long_Long_Integer := abs N;
      Frac : constant String :=
        Image (A mod Long_Long_Integer (Scale) + Long_Long_Integer (Scale));
   begin
      return (if N < 0 then "-" else "")
        & Image (A / Long_Long_Integer (Scale)) & "."
        & Frac (Frac'First + 1 .. Frac'Last);
   end Fixed;

   --  The SCL rate in kHz with three decimals, rounded down
   function KHz (Clock, Cycles : Positive) return String is
     (Fixed (Long_Long_Integer (Clock / Cycles), 1_000));

   Bus : aliased Fake.Controller;

   ------------------
   -- The solvers --
   ------------------

   procedure Solvers is
      Rates : constant array (1 .. 3) of Bus_Rate :=
        [100_000, 400_000, 1_000_000];
   begin
      Put_Line ("RP2350 DW_apb_i2c at clk_sys 150 MHz");
      Put_Line ("  rate  mode       LCNT  HCNT SPKLEN HOLD  period   SCL kHz");
      for R of Rates loop
         declare
            T : constant DW_Timing := Solve_DW (150_000_000, R);
         begin
            Put_Line
              (Pad (Image (R / 1_000), 6) & "  "
               & T.Mode'Image & [1 .. 10 - T.Mode'Image'Length => ' ']
               & Pad (Image (T.LCNT), 5) & Pad (Image (T.HCNT), 6)
               & Pad (Image (T.SPKLEN), 7) & Pad (Image (T.Hold), 5)
               & Pad (Image (DW_Low (T) + DW_High (T)), 8)
               & Pad (KHz (150_000_000, DW_Low (T) + DW_High (T)), 10));
            Check ("DW settings valid for" & R'Image,
                   DW_Valid (150_000_000, R, T));
         end;
      end loop;

      for Clock of Clock_List'[16_000_000, 150_000_000] loop
         Put_Line ("STM32G4 I2C_TIMINGR at I2CCLK "
                   & Image (Clock / 1_000_000) & " MHz");
         Put_Line ("  rate PRESC SCLL SCLH SCLDEL SDADEL  TIMINGR");
         for R of Rates loop
            declare
               T  : ST_Timing;
               OK : Boolean;
               W  : Unsigned_32;
            begin
               Solve_ST (Clock, R, T, OK);
               W := Shift_Left (Unsigned_32 (T.PRESC), 28)
                 or Shift_Left (Unsigned_32 (T.SCLDEL), 20)
                 or Shift_Left (Unsigned_32 (T.SDADEL), 16)
                 or Shift_Left (Unsigned_32 (T.SCLH), 8)
                 or Unsigned_32 (T.SCLL);
               declare
                  H : String (1 .. 8);
                  V : Unsigned_32 := W;
               begin
                  for I in reverse H'Range loop
                     H (I) := Hex (Integer (V and 15) + 1);
                     V := Shift_Right (V, 4);
                  end loop;
                  Put_Line
                    (Pad (Image (R / 1_000), 6) & Pad (Image (T.PRESC), 6)
                     & Pad (Image (T.SCLL), 5) & Pad (Image (T.SCLH), 5)
                     & Pad (Image (T.SCLDEL), 7) & Pad (Image (T.SDADEL), 7)
                     & "  0x" & H);
               end;
               Check ("ST settings found and valid for" & R'Image,
                      OK and then ST_Valid (Clock, R, T));
            end;
         end loop;
      end loop;

      --  RM0440 Rev 9, Table 360 (I2CCLK 16 MHz): ST's own examples
      --  assume tSYNC1 + tSYNC2 of about 1000 ns at 100 kHz; Keel
      --  allows only the 4 cycles the reference manual guarantees
      declare
         ST_100 : constant ST_Timing := (3, 4, 2, 16#0F#, 16#13#);
         ST_400 : constant ST_Timing := (1, 3, 2, 3, 9);
      begin
         Check ("RM0440 Table 360, 100 kHz: passes Keel's check is "
                & ST_Valid (16_000_000, 100_000, ST_100)'Image,
                not ST_Valid (16_000_000, 100_000, ST_100));
         Check ("RM0440 Table 360, 400 kHz: passes Keel's check is "
                & ST_Valid (16_000_000, 400_000, ST_400)'Image,
                not ST_Valid (16_000_000, 400_000, ST_400));
      end;
   end Solvers;

   -------------------------
   -- Scan and bus clear --
   -------------------------

   procedure Scan_And_Clear is
      Found : Regs.Presence;
      Count : Natural;
      Stat  : Keel.Bus.I2C.Status;
      R     : Clear_Result;
      N     : Natural;
   begin
      Fake.Reset_Bus;
      for A of Address_List'[16#10#, 16#3C#, 16#44#, 16#77#] loop
         Fake.Attach_Registers (A);
      end loop;
      Regs.Scan (Bus, Found, Count, Stat);
      Put ("scan:");
      for A in Found'Range loop
         if Found (A) then
            Put (" 0x" & Hex (Natural (A) / 16 + 1)
                 & Hex (Natural (A) mod 16 + 1));
         end if;
      end loop;
      New_Line;
      Check ("scan finds the four devices", Stat = Ok and then Count = 4);
      Check ("scan is 112 one-byte reads",
             Fake.Statistics.Transfers = 112);
      Put_Line ("scan time at 100 kHz, computed:"
                & Long_Long_Integer'Image
                    (Fake.Statistics.Busy_ns / 1_000_000) & " ms");

      --  A target in the middle of a byte, holding SDA low
      Fake.Hold_SDA (5);
      Regs.Scan (Bus, Found, Count, Stat);
      Check ("a stuck bus fails the scan: " & Stat'Image,
             Stat = Bus_Stuck);
      Clear_Bus (R, N);
      Put_Line ("clear: " & R'Image & "," & N'Image & " clocks");
      Check ("clear frees SDA after 5 clocks", R = Recovered and then N = 5);
      Regs.Scan (Bus, Found, Count, Stat);
      Check ("the scan works again", Stat = Ok and then Count = 4);

      Fake.Hold_SDA (20);
      Clear_Bus (R, N);
      Put_Line ("clear: " & R'Image & "," & N'Image & " clocks");
      Check ("nine clocks are not enough for 20", R = SDA_Stuck
             and then N = 9);
      Fake.Reset_Bus;
      Clear_Bus (R, N);
      Check ("an idle bus needs no clocks", R = Was_Idle and then N = 0);
   end Scan_And_Clear;

   -------------
   -- SHT4x --
   -------------

   procedure SHT is
      Dev  : Humid.Device;
      Stat : Reading_Status;
      T    : Humid.Centi_Celsius;
      RH   : Humid.Centi_Percent;
      Tries : Natural := 0;
   begin
      Check ("CRC-8 of 0xBEEF is 0x92 (datasheet 4.4)",
             Humid.CRC8 (16#BE#, 16#EF#) = 16#92#);
      Check ("T of 0 is -45.00, of 65535 is 130.00",
             Humid.Temperature (0) = -4_500
             and then Humid.Temperature (65_535) = 13_000);
      Check ("RH crops to 0 and 100.00",
             Humid.Humidity (0) = 0 and then Humid.Humidity (65_535) = 10_000);
      Fake.Reset_Bus;
      Fake.Attach_Model (Humid.Default_Address, Models.SHT_Write'Access,
                         Models.SHT_Read'Access);
      Humid.Start (Dev, Bus, Stat);
      loop
         Tries := Tries + 1;
         Humid.Collect (Dev, Bus, T, RH, Stat);
         exit when Stat /= Not_Ready or else Tries = 5;
      end loop;
      Put_Line ("sht4x: " & Fixed (Long_Long_Integer (T)) & " C "
                & Fixed (Long_Long_Integer (RH)) & " %RH after"
                & Tries'Image & " reads");
      Check ("SHT4x: two refused reads, then 25.00 C, 56.50 %RH",
             Stat = Ok and then Tries = 3 and then T = 2_500
             and then RH = 5_650);
      Models.SHT_Bad_CRC := True;
      Models.SHT_Busy := 0;
      Humid.Start (Dev, Bus, Stat);
      Humid.Collect (Dev, Bus, T, RH, Stat);
      Check ("SHT4x: a spoiled CRC is Bad_CRC", Stat = Bad_CRC);
      Models.SHT_Bad_CRC := False;
   end SHT;

   --------------
   -- BME280 --
   --------------

   --  A calibration made up for the test: not from a real part. The
   --  proof covers every calibration; this one gives readings in a
   --  room's range, so the comparisons mean something.
   Cal : constant KB.Calibration :=
     (T1 => 27_000, T2 => 26_000, T3 => 50,
      P1 => 36_000, P2 => -10_000, P3 => 3_000, P4 => 5_000,
      P5 => -100, P6 => -7, P7 => 10_000, P8 => -10_000, P9 => 5_000,
      H1 => 75, H2 => 360, H3 => 0, H4 => 320, H5 => 50, H6 => 30);

   --  The datasheet's double-precision formulas (8.1)
   procedure Reference
     (ADC_T, ADC_P, ADC_H : Natural; T, P, H : out Long_Float)
   is
      V1, V2, Fine, Pr, VH : Long_Float;
   begin
      V1 := (Long_Float (ADC_T) / 16_384.0 - Long_Float (Cal.T1) / 1_024.0)
        * Long_Float (Cal.T2);
      V2 := (Long_Float (ADC_T) / 131_072.0 - Long_Float (Cal.T1) / 8_192.0)
        * (Long_Float (ADC_T) / 131_072.0 - Long_Float (Cal.T1) / 8_192.0)
        * Long_Float (Cal.T3);
      Fine := Long_Float'Truncation (V1 + V2);
      T := (V1 + V2) / 5_120.0;
      V1 := Fine / 2.0 - 64_000.0;
      V2 := V1 * V1 * Long_Float (Cal.P6) / 32_768.0;
      V2 := V2 + V1 * Long_Float (Cal.P5) * 2.0;
      V2 := V2 / 4.0 + Long_Float (Cal.P4) * 65_536.0;
      V1 := (Long_Float (Cal.P3) * V1 * V1 / 524_288.0
             + Long_Float (Cal.P2) * V1) / 524_288.0;
      V1 := (1.0 + V1 / 32_768.0) * Long_Float (Cal.P1);
      Pr := 1_048_576.0 - Long_Float (ADC_P);
      Pr := (Pr - V2 / 4_096.0) * 6_250.0 / V1;
      V1 := Long_Float (Cal.P9) * Pr * Pr / 2_147_483_648.0;
      V2 := Pr * Long_Float (Cal.P8) / 32_768.0;
      P := Pr + (V1 + V2 + Long_Float (Cal.P7)) / 16.0;
      VH := Fine - 76_800.0;
      VH := (Long_Float (ADC_H) - (Long_Float (Cal.H4) * 64.0
             + Long_Float (Cal.H5) / 16_384.0 * VH))
        * (Long_Float (Cal.H2) / 65_536.0
           * (1.0 + Long_Float (Cal.H6) / 67_108_864.0 * VH
              * (1.0 + Long_Float (Cal.H3) / 67_108_864.0 * VH)));
      VH := VH * (1.0 - Long_Float (Cal.H1) * VH / 524_288.0);
      H := Long_Float'Max (0.0, Long_Float'Min (100.0, VH));
   end Reference;

   --  The calibration as the chip holds it, little-endian
   procedure Load_BME280 (Addr : Device_Address) is
      function Lo (V : Integer) return Byte is
        (Byte ((if V < 0 then V + 65_536 else V) mod 256));
      function Hi (V : Integer) return Byte is
        (Byte ((if V < 0 then V + 65_536 else V) / 256));
      H4 : constant Natural := Cal.H4 mod 4_096;
      H5 : constant Natural := Cal.H5 mod 4_096;
   begin
      Fake.Attach_Registers (Addr);
      Fake.Poke (Addr, 16#D0#, [16#60#]);
      Fake.Poke (Addr, 16#88#,
        [Lo (Cal.T1), Hi (Cal.T1), Lo (Cal.T2), Hi (Cal.T2),
         Lo (Cal.T3), Hi (Cal.T3), Lo (Cal.P1), Hi (Cal.P1),
         Lo (Cal.P2), Hi (Cal.P2), Lo (Cal.P3), Hi (Cal.P3),
         Lo (Cal.P4), Hi (Cal.P4), Lo (Cal.P5), Hi (Cal.P5),
         Lo (Cal.P6), Hi (Cal.P6), Lo (Cal.P7), Hi (Cal.P7),
         Lo (Cal.P8), Hi (Cal.P8), Lo (Cal.P9), Hi (Cal.P9),
         0, Byte (Cal.H1)]);
      Fake.Poke (Addr, 16#E1#,
        [Lo (Cal.H2), Hi (Cal.H2), Byte (Cal.H3), Byte (H4 / 16),
         Byte (H5 mod 16 * 16 + H4 mod 16), Byte (H5 / 16),
         Byte (if Cal.H6 < 0 then Cal.H6 + 256 else Cal.H6)]);
   end Load_BME280;

   procedure Set_Raw (Addr : Device_Address; T, P, H : Natural) is
   begin
      Fake.Poke (Addr, 16#F7#,
        [Byte (P / 2**12), Byte (P / 2**4 mod 256), Byte (P mod 16 * 16),
         Byte (T / 2**12), Byte (T / 2**4 mod 256), Byte (T mod 16 * 16),
         Byte (H / 256), Byte (H mod 256)]);
   end Set_Raw;

   procedure BME is
      Dev   : Weather.Device;
      Stat  : Reading_Status;
      R     : KB.Reading;
      Rt, Rp, Rh : Long_Float;
      Max_T, Max_P, Max_H : Long_Float := 0.0;
      Agree : Boolean := True;
      Samples : Natural := 0;
      Port  : aliased Adapter.Port (Bus'Access);
      Other : BME280.I2C_Sensors.BME280_I2C_Sensor
        (Port'Unchecked_Access, 16#77#);
   begin
      Fake.Reset_Bus;
      Load_BME280 (16#77#);
      Weather.Initialize (Dev, Bus, Stat);
      Check ("BME280: id 0x60, calibration read", Stat = Ok);
      Weather.Start (Dev, Bus, Stat);
      Check ("BME280: forced mode written as 0x25",
             Fake.Peek (16#77#, 16#F4#) = 16#25#
             and then Fake.Peek (16#77#, 16#F2#) = 1);
      Fake.Poke (16#77#, 16#F3#, [2#1000#]);
      Weather.Collect (Dev, Bus, R, Stat);
      Check ("BME280: measuring bit set is Not_Ready", Stat = Not_Ready);
      Fake.Poke (16#77#, 16#F3#, [0]);

      --  Raw values across the sensor's range, against the doubles
      for T in 0 .. 20 loop
         for P in 0 .. 20 loop
            declare
               ADC_T : constant Natural := 400_000 + T * 10_000;
               ADC_P : constant Natural := 250_000 + P * 20_000;
               ADC_H : constant Natural := 20_000 + (T + P) * 1_000;
            begin
               Set_Raw (16#77#, ADC_T, ADC_P, ADC_H);
               Weather.Collect (Dev, Bus, R, Stat);
               Reference (ADC_T, ADC_P, ADC_H, Rt, Rp, Rh);
               if Stat = Ok then
                  Samples := Samples + 1;
                  Max_T := Long_Float'Max
                    (Max_T, abs (Long_Float (R.Centi_C) / 100.0 - Rt));
                  Max_P := Long_Float'Max
                    (Max_P, abs (Long_Float (R.Pascals) - Rp));
                  Max_H := Long_Float'Max
                    (Max_H, abs (Long_Float (R.Centi_RH) / 100.0 - Rh));
               else
                  Agree := False;
               end if;
            end;
         end loop;
      end loop;
      Put_Line ("bme280 vs datasheet doubles," & Samples'Image
                & " readings: max diff "
                & Fixed (Long_Long_Integer (Max_T * 1000.0), 1000) & " C, "
                & Fixed (Long_Long_Integer (Max_P * 1000.0), 1000) & " Pa, "
                & Fixed (Long_Long_Integer (Max_H * 1000.0), 1000) & " %RH");
      --  The integer formulas are not the doubles rounded: they keep
      --  t_fine, pressure and humidity to 1, 1/256 Pa and 1/1024 %RH,
      --  and the reading rounds to 0.01 C, 1 Pa and 0.01 %RH
      Check ("BME280: within 0.01 C, 1 Pa, 0.02 %RH of the doubles",
             Agree and then Max_T <= 0.01 and then Max_P <= 1.0
             and then Max_H <= 0.02);

      --  One reading, and the same through Reznik's driver
      Set_Raw (16#77#, 519_888, 415_148, 32_000);
      Weather.Collect (Dev, Bus, R, Stat);
      Put_Line ("keel:   " & Fixed (Long_Long_Integer (R.Centi_C)) & " C "
                & Image (R.Pascals) & " Pa "
                & Fixed (Long_Long_Integer (R.Centi_RH)) & " %RH");
      declare
         OK : Boolean;
         M  : BME280.Measurement;
         DC : BME280.Deci_Celsius;
      begin
         Check ("bme280 crate: chip id through keel_adl_compat",
                Other.Check_Chip_Id);
         Other.Read_Measurement (M, OK);
         --  Reznik's driver reads the calibration itself
         declare
            Got : Boolean;
         begin
            Other.Read_Calibration (Got);
            OK := OK and then Got;
         end;
         DC := Other.Temperature (M);
         Put_Line ("bme280: "
                   & Fixed (Long_Long_Integer (Long_Float (DC) * 100.0), 1000)
                   & " C"
                   & BME280.Pressure_Pa'Image (Other.Pressure (M, DC))
                   & " Pa"
                   & BME280.Relative_Humidity'Image (Other.Humidity (M, DC))
                   & " %RH");
         Check ("bme280 crate: within 0.01 C, 1 Pa, 0.01 %RH of Keel",
                OK
                and then abs (Long_Float (DC) / 10.0
                              - Long_Float (R.Centi_C) / 100.0) <= 0.01
                and then abs (Long_Float (Other.Pressure (M, DC))
                              - Long_Float (R.Pascals)) <= 1.0
                and then abs (Long_Float (Other.Humidity (M, DC))
                              - Long_Float (R.Centi_RH) / 100.0) <= 0.01);
      end;
   end BME;

   ----------------
   -- VEML7700 --
   ----------------

   procedure VEML is
      Dev    : Light.Device;
      Stat   : Reading_Status;
      Lux    : Milli_Lux;
      Counts : Keel.Drivers.VEML7700.Count;
      Done   : Boolean;
      Valid  : Boolean;
   begin
      Check ("VEML7700: 0.0042 lx a count at gain 2, 800 ms",
             Resolution ((G => 4, IT => 3)) = 42);
      Check ("VEML7700: 2.1504 lx a count at gain 1/8, 25 ms",
             Resolution ((G => 1, IT => -2)) = 21_504);
      --  The application note's worked example: 5581 counts at gain
      --  1/4 and 100 ms is 1500 lx, and 1658 lx corrected
      To_Lux ((G => 2, IT => 0), 5_581, Lux, Valid);
      Put_Line ("veml7700: 5581 counts at 1/4, 100 ms: "
                & Fixed (Lux, 1000) & " lx corrected, "
                & Fixed (5_581 * 2_688 / 10, 1000) & " lx linear");
      Check ("VEML7700: the app note's 1658 lx", Valid
             and then Lux / 1000 = 1_658);

      Fake.Reset_Bus;
      Fake.Attach_Model (16#10#, Models.VEML_Write'Access,
                         Models.VEML_Read'Access);
      Light.Initialize (Dev, Bus, Stat);
      Check ("VEML7700: id 0x81, powered on", Stat = Ok
             and then Models.VEML_Conf = 16#1000#);
      --  The model is linear, as the real part is only up to about
      --  1000 lx: its corrected readings above that show the
      --  correction applied, not what a real VEML7700 would read
      for Room of Light_List'[5_000, 300_000, 3_000_000, 8_000_000] loop
         Models.VEML_Light := Room;
         Put ("veml7700 at " & Fixed (Room, 1000) & " lx:");
         declare
            Last : Setting;
            Lin  : Milli_Lux;
         begin
            loop
               Last := Light.Current (Dev);
               Put (" G" & Image (Last.G) & "/IT" & Image (Last.IT));
               Light.Step (Dev, Bus, Lux, Counts, Done, Stat);
               exit when Done;
            end loop;
            Lin := Long_Long_Integer (Counts)
              * Long_Long_Integer (Resolution (Last)) / 10;
            Put_Line (" ->" & Counts'Image & " counts, "
                      & Fixed (Lin, 1000) & " lx linear, "
                      & Fixed (Lux, 1000) & " lx reported");
            To_Lux (Last, Counts, Lin, Valid);
            Check ("VEML7700: at " & Fixed (Room, 1000)
                   & " lx, the count converted at its setting",
                   Stat = Ok and then Valid and then Lin = Lux);
         end;
      end loop;
   end VEML;

   -------------------------
   -- SSD1306 and INA219 --
   -------------------------

   procedure Display_And_Power is
      Dev  : OLED.Device;
      F    : OLED.Frame;
      Stat : Reading_Status;
      KS   : Keel.Status;
      Before : Natural;
      uA   : Integer;
   begin
      Fake.Reset_Bus;
      Fake.Open (Bus, 400_000);
      Fake.Attach_Registers (16#3C#);
      OLED.Initialize (Dev, Bus, Stat);
      Check ("SSD1306: 26 bytes of commands", Stat = Ok
             and then Fake.Log_Entry (1).Out_N = 26);
      OLED.Clear (F);
      OLED.Set (F, 0, 0);
      OLED.Set (F, 127, 63);
      Check ("SSD1306: pixel (127, 63) is bit 7 of page 7, column 127",
             OLED.Is_Set (F, 127, 63) and then F (7, 127) = 16#80#);
      Before := Fake.Statistics.Transfers;
      OLED.Flush (Dev, Bus, F, Stat);
      Check ("SSD1306: a frame is a window and 8 transfers of 129",
             Stat = Ok and then Fake.Statistics.Transfers = Before + 9
             and then Fake.Log_Entry (Fake.Log_Length).Out_N = 129);
      Put_Line ("ssd1306 start-up and one frame at 400 kHz, computed:"
                & Long_Long_Integer'Image
                    (Fake.Statistics.Busy_ns / 1_000) & " us");
      Fake.Open (Bus, 100_000);

      Fake.Reset_Bus;
      Fake.Attach_Registers (16#40#);
      Check ("INA219: calibration for 100 uA and 0.1 ohm is 4096",
             Power.Calibration_For (100, 100) = 4_096);
      Power.Calibrate (Bus, 4_096, KS);
      Check ("INA219: calibration written MSB first",
             KS = Keel.Ok and then Fake.Peek (16#40#, 16#05#) = 16#10#
             and then Fake.Peek (16#40#, 16#06#) = 16#00#);
      Fake.Poke (16#40#, 16#04#, [16#FF#, 16#9C#]);   --  -100
      Power.Read_Current (Bus, 100, uA, KS);
      Check ("INA219: current register -100 is -10000 uA",
             KS = Keel.Ok and then uA = -10_000);
   end Display_And_Power;
begin
   Fake.Open (Bus);
   Solvers;
   Scan_And_Clear;
   SHT;
   BME;
   VEML;
   Display_And_Power;
   if Failures = 0 then
      Put_Line ("i2c_host: all passed");
   else
      Put_Line ("i2c_host:" & Failures'Image & " FAILED");
      raise Program_Error;
   end if;
end I2C_Host;
