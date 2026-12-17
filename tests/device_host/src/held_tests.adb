--  SPDX-License-Identifier: Apache-2.0
with Ada.Text_IO; use Ada.Text_IO;
with Interfaces; use Interfaces;
with Keel;
with Keel.Bus.CAN;
with Keel.Bus.SPI;
with Keel.Bus.SPI.Fake;
with Keel.DMA;
with Keel.DMA.Buffers;
with Keel.GPIO; use Keel.GPIO;
with Keel.GPIO.Fake;
with Keel.GPIO.Output_Adapter;
with Keel.GPIO.Output_Signature;
with Keel.PWM;
with Keel.PWM.Chip_Limits;
with Keel.Drivers.TB6612;
with Keel.Device; use Keel.Device;
with Keel.Device.SPI_Bus; use Keel.Device.SPI_Bus;
with Keel.Device.SPI_Bus.Bus_Adapter;
with Keel.Device.PWM; use Keel.Device.PWM;
with Keel.Device.PWM.Bus_Adapter;
with Keel.Device.ST7789; use Keel.Device.ST7789;
with Keel.Device.ST7789.SPI;
with Keel.Device.MCP2515.SPI;
with Keel.Device.TB6612; use Keel.Device.TB6612;
with Keel.Device.TB6612.Motor;
with Host_Clock;
with Panel_Model;
with CAN_Models;

package body Held_Tests is
   package SF renames Keel.Bus.SPI.Fake;
   package Spi_Sig is new Keel.Bus.SPI.Device_Signature
     (SF.Device, SF.Acquire, SF.Release, SF.Write, SF.Exchange,
      SF.Start_Stream, SF.Finish_Stream);
   package On_Spi is new Keel.Device.SPI_Bus.Bus_Adapter (Spi_Sig);
   package On_CAN is new Keel.Device.SPI_Bus.Bus_Adapter (CAN_Models.Link);

   package Fake_Pins is new Keel.GPIO.Output_Signature
     (Keel.GPIO.Fake.Output_Pin, Keel.GPIO.Fake.Set);
   package As_Lines is new Keel.GPIO.Output_Adapter (Fake_Pins);

   --  A PWM output that remembers its level
   type Fake_PWM is limited record
      S : Keel.PWM.Setting;
      Level : Keel.PWM.Count := 0;
   end record;
   procedure Set_Level (O : in out Fake_PWM; Level : Keel.PWM.Count) is
   begin
      O.Level := Level;
   end Set_Level;
   function Setting_Of (O : Fake_PWM) return Keel.PWM.Setting is (O.S);
   package On_PWM is new Keel.Device.PWM.Bus_Adapter
     (Fake_PWM, Set_Level, Setting_Of);

   package Screen_SPI is new Keel.Device.ST7789.SPI (Host_Clock.Fits);
   package CAN_SPI is new Keel.Device.MCP2515.SPI (CAN_Models.Timer);
   package Motors is new Keel.Device.TB6612.Motor (Max_Step => 50);

   package Pixels is new Keel.DMA.Buffers (Unsigned_16, 240 * 240);

   procedure Run (Failures : in out Natural) is
      procedure Check (Name : String; OK : Boolean) is
      begin
         Put_Line ((if OK then "ok:   " else "FAIL: ") & Name);
         if not OK then
            Failures := Failures + 1;
         end if;
      end Check;
      Stat : Keel.Device.Status;
      use type Keel.Status;
      use type Keel.PWM.Duty;
      use type Keel.Bus.CAN.Standard_Id;
      use type Keel.Drivers.TB6612.Mode;
      S : Keel.Status;
   begin
      ---------------------------------------------------------------
      --  SPI hold and stream
      ---------------------------------------------------------------
      declare
         Chip : aliased SF.Device (CS => 13);
         Dev : aliased On_Spi.Device (Chip'Access);
         H : Keel.Device.Status;
      begin
         SF.Reset_Bus;
         SF.Attach (Chip, (Mode => 0, Max_Rate => 10_000_000), S);
         Dev.Open ((Chip_Select_Line => 13, others => <>), Stat);
         Dev.Acquire (H);
         Check ("SPI Acquire holds the chip select",
                H = Ok and then Dev.Is_Held and then SF.Holds (Chip));
         Dev.Acquire (H);
         Check ("SPI Acquire twice -> In_Use", H = In_Use);
         Dev.Write ([1, 2], Stat);
         Check ("SPI Write while held keeps the chip select",
                Stat = Ok and then SF.Holds (Chip));
         Dev.Release (H);
         Check ("SPI Release gives it back",
                H = Ok and then not Dev.Is_Held
                and then not SF.Holds (Chip));
         Dev.Release (H);
         Check ("SPI Release when not held -> Not_Supported",
                H = Not_Supported);
         Dev.Start_Stream (Keel.DMA.No_Region, 1, H);
         Check ("SPI Start_Stream when not held -> Invalid_Config",
                H = Invalid_Config);
      end;

      ---------------------------------------------------------------
      --  PWM handle
      ---------------------------------------------------------------
      declare
         O : aliased Fake_PWM;
         P : On_PWM.Device (O'Access);
         Solved : Keel.PWM.Setting;
         KS : Keel.Status;
      begin
         Keel.PWM.Solve
           (Keel.PWM.Chip_Limits.RP2350_Slice, 150_000_000.0,
            20_000.0, Keel.PWM.Trailing_Edge, Solved, KS);
         O.S := Solved;
         P.Open ((Frequency => 1_000.0, Duty_Cycle => 0.25), Stat);
         Check ("PWM Open at 25 %",
                KS = Keel.Ok and then Stat = Ok and then P.Is_Open
                and then abs (O.Level - P.Full_Level_Of / 4) <= 1);
         P.Set_Level (P.Full_Level_Of, Stat);
         Check ("PWM Set_Level full",
                Stat = Ok and then Natural (O.Level) = P.Full_Level_Of
                and then P.Duty_Cycle_Of = 1.0);
         P.Set_Frequency (1_000.0, Stat);
         Check ("PWM another frequency -> Not_Supported",
                Stat = Not_Supported);
         P.Close;
         Check ("PWM Close -> level 0, closed",
                O.Level = 0 and then not P.Is_Open);
      end;

      ---------------------------------------------------------------
      --  ST7789
      ---------------------------------------------------------------
      declare
         TFT : aliased SF.Device (CS => 13);
         Dev : aliased On_Spi.Device (TFT'Access);
         DC : aliased Keel.GPIO.Fake.Output_Pin (9);
         RST : aliased Keel.GPIO.Fake.Output_Pin (8);
         DC_Line : aliased As_Lines.Line (DC'Access);
         RST_Line : aliased As_Lines.Line (RST'Access);
         Scr : Screen_SPI.Screen (Dev'Access, DC_Line'Access,
                                  RST_Line'Access);
         Buf : Pixels.Buffer;
         Area : Keel.DMA.Region;
         Done : Keel.DMA.Receipt;
      begin
         SF.Reset_Bus;
         Keel.GPIO.Fake.Reset_All;
         SF.Attach (TFT, (Mode => 0, Max_Rate => 32_000_000), S);
         Keel.GPIO.Fake.Claim (DC, (Initial => High, others => <>), S);
         Keel.GPIO.Fake.Claim (RST, (Initial => High, others => <>), S);
         Panel_Model.Connect (SF.Number_Of (TFT), 9);
         SF.Listen (Panel_Model.Hear'Access);
         Screen_SPI.Open (Scr, 0, Stat);
         Check ("ST7789 Open on a closed handle -> Not_Open",
                Stat = Not_Open);
         Dev.Open ((Chip_Select_Line => 13, others => <>), Stat);
         Panel_Model.Clear_Log;
         Screen_SPI.Open (Scr, 0, Stat);
         Check ("ST7789 Open: reset and setup",
                Stat = Ok and then Screen_SPI.Is_Open (Scr));
         Screen_SPI.Fill (Scr, Full_Screen, Red, Stat);
         Check ("ST7789 Fill red: every pixel 0xF800",
                Stat = Ok and then Panel_Model.View (0, 0, 0, 80)
                                   = 16#F800#
                and then Panel_Model.View (239, 239, 0, 80) = 16#F800#
                and then Panel_Model.Pixels_Written = 57_600);
         Pixels.Fill (Buf, 16#07E0#);
         Pixels.Lend (Buf, Area);
         Screen_SPI.Start_Window (Scr, Full_Screen, Area, Stat);
         Check ("ST7789 Start_Window streams",
                Stat = Ok and then Screen_SPI.Is_Streaming (Scr));
         Screen_SPI.Fill (Scr, Full_Screen, Blue, Stat);
         Check ("ST7789 Fill while streaming -> In_Use", Stat = In_Use);
         Screen_SPI.Finish_Window (Scr, Done, Stat);
         Pixels.Reclaim (Buf, Done);
         Check ("ST7789 DMA frame green",
                Stat = Ok and then not Screen_SPI.Is_Streaming (Scr)
                and then Panel_Model.View (5, 5, 0, 80) = 16#07E0#
                and then Panel_Model.View (200, 100, 0, 80) = 16#07E0#);
         Check ("ST7789 RGB (255, 0, 0) = 0xF800",
                RGB (255, 0, 0) = 16#F800#
                and then RGB (0, 255, 0) = 16#07E0#);
      end;

      ---------------------------------------------------------------
      --  MCP2515
      ---------------------------------------------------------------
      declare
         package CAN renames Keel.Bus.CAN;
         A_Dev : aliased CAN_Models.Device (1);
         B_Dev : aliased CAN_Models.Device (2);
         A_H : aliased On_CAN.Device (A_Dev'Access);
         B_H : aliased On_CAN.Device (B_Dev'Access);
         A : CAN_SPI.Controller (A_H'Access);
         B : CAN_SPI.Controller (B_H'Access);
         F : CAN.Frame;
         Got : Boolean;
         Health : CAN.Health;
      begin
         CAN_Models.Power_On (1);
         CAN_Models.Power_On (2);
         CAN_Models.Connect (True);
         A_H.Open ((others => <>), Stat);
         B_H.Open ((others => <>), Stat);
         CAN_SPI.Open (A, 8_000_000, 500_000, Stat);
         CAN_SPI.Open (B, 8_000_000, 500_000, Stat);
         Check ("MCP2515 both open at 500 kbit/s",
                Stat = Ok and then CAN_SPI.Is_Open (A)
                and then CAN_SPI.Is_Open (B));
         F := (Id => (Kind => CAN.Standard_Format, Base => 16#123#),
               others => <>);
         CAN_SPI.Send (A, F, Stat);
         for I in 1 .. 20 loop
            CAN_Models.Step;
         end loop;
         CAN_SPI.Receive (B, F, Got, Stat);
         Check ("MCP2515 B receives A's 0x123",
                Stat = Ok and then Got
                and then F.Id.Base = 16#123#);
         CAN_SPI.Receive (B, F, Got, Stat);
         Check ("MCP2515 nothing more -> not Got", Stat = Ok and then not Got);
         CAN_SPI.Check_Health (A, Health, Stat);
         Check ("MCP2515 health ok", Stat = Ok and then CAN_SPI.Sent_Of (A) = 1);
      end;

      ---------------------------------------------------------------
      --  TB6612
      ---------------------------------------------------------------
      declare
         IN1 : aliased Keel.GPIO.Fake.Output_Pin (2);
         IN2 : aliased Keel.GPIO.Fake.Output_Pin (3);
         STBY : aliased Keel.GPIO.Fake.Output_Pin (4);
         L1 : aliased As_Lines.Line (IN1'Access);
         L2 : aliased As_Lines.Line (IN2'Access);
         LS : aliased As_Lines.Line (STBY'Access);
         O : aliased Fake_PWM;
         P : aliased On_PWM.Device (O'Access);
         M : Motors.Motor (L1'Access, L2'Access, LS'Access, P'Access);
         Solved : Keel.PWM.Setting;
         KS : Keel.Status;
      begin
         Keel.GPIO.Fake.Reset_All;
         Keel.GPIO.Fake.Claim (IN1, (Initial => Low, others => <>), S);
         Keel.GPIO.Fake.Claim (IN2, (Initial => Low, others => <>), S);
         Keel.GPIO.Fake.Claim (STBY, (Initial => Low, others => <>), S);
         Keel.PWM.Solve
           (Keel.PWM.Chip_Limits.RP2350_Slice, 150_000_000.0,
            20_000.0, Keel.PWM.Trailing_Edge, Solved, KS);
         O.S := Solved;
         Motors.Open (M, Stat);
         Check ("TB6612 Open before the PWM is open -> Not_Open",
                Stat = Not_Open);
         P.Open ((others => <>), Stat);
         Motors.Open (M, Stat);
         Check ("TB6612 Open: standby, STBY low",
                Stat = Ok and then Keel.GPIO.Fake.Driven (STBY) = Low);
         Motors.Set_Speed (M, 50, Stat);
         Check ("TB6612 speed before arming -> Not_Supported",
                Stat = Not_Supported);
         Motors.Arm (M, Stat);
         Check ("TB6612 armed", Stat = Ok and then Motors.Is_Armed (M));
         Motors.Set_Speed (M, 100, Stat);
         Check ("TB6612 100 % limited to Max_Step 50: clockwise, half",
                Stat = Ok and then Motors.Speed_Of (M) = 50
                and then Motors.Mode_Of (M) = Keel.Drivers.TB6612.Clockwise
                and then Keel.GPIO.Fake.Driven (IN1) = High
                and then Keel.GPIO.Fake.Driven (IN2) = Low
                and then Keel.GPIO.Fake.Driven (STBY) = High
                and then abs (Natural (O.Level) - P.Full_Level_Of / 2)
                         <= 1);
         Motors.Set_Speed (M, 100, Stat);
         Check ("TB6612 again: full speed",
                Stat = Ok and then Motors.Speed_Of (M) = 100
                and then Natural (O.Level) = P.Full_Level_Of);
         Motors.Set_Speed (M, -100, Stat);
         Check ("TB6612 reversal limited to 50",
                Stat = Ok and then Motors.Speed_Of (M) = 50);
         Motors.Set_Speed (M, -100, Stat);
         Motors.Set_Speed (M, -100, Stat);
         Motors.Set_Speed (M, -100, Stat);
         Check ("TB6612 counter-clockwise at full",
                Motors.Speed_Of (M) = -100
                and then Keel.GPIO.Fake.Driven (IN1) = Low
                and then Keel.GPIO.Fake.Driven (IN2) = High);
         Motors.Disarm (M, Stat);
         Check ("TB6612 disarm: standby, speed 0",
                Stat = Ok and then not Motors.Is_Armed (M)
                and then Motors.Speed_Of (M) = 0
                and then Keel.GPIO.Fake.Driven (STBY) = Low);
      end;
   end Run;
end Held_Tests;
