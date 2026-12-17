--  SPDX-License-Identifier: Apache-2.0
--  The Pico 2 W's buses and the three devices on them, at library
--  level: an ST7789 panel on SPI1 (SCK GP10, TX GP11, RX GP12, CS
--  GP13, D/CX GP9, RST GP8); an MCP2515 on SPI0 (SCK GP18, TX GP19,
--  RX GP20, CS GP17); and TB6612 channel A (PWMA GP2, AIN1 GP3,
--  AIN2 GP4, STBY GP5).
with Keel.Bus.SPI;
with Keel.Bus.SPI.RP2350;
with Keel.GPIO.Output_Adapter;
with Keel.GPIO.Output_Signature;
with Keel.GPIO.RP2350;
with Keel.PWM.RP2350;
with Keel.Time;
with Keel.Time.Bare;
with Keel.Device.SPI_Bus.Bus_Adapter;
with Keel.Device.PWM.Bus_Adapter;
with Keel.Device.ST7789.SPI;
with Keel.Device.MCP2515.SPI;
with Keel.Device.TB6612.Motor;

package Rig is
   package SPI renames Keel.Bus.SPI.RP2350;
   package GPIO renames Keel.GPIO.RP2350;

   package Timer is new Keel.Time.Clock_Signature
     (Keel.Time.Bare.Clock, Keel.Time.Bare.Wait_Until);

   package Spi_Sig is new Keel.Bus.SPI.Device_Signature
     (SPI.Device, SPI.Acquire, SPI.Release, SPI.Write, SPI.Exchange,
      SPI.Start_Stream, SPI.Finish_Stream);
   package On_Spi is new Keel.Device.SPI_Bus.Bus_Adapter (Spi_Sig);

   package Pins is new Keel.GPIO.Output_Signature (GPIO.Output_Pin, GPIO.Set);
   package As_Lines is new Keel.GPIO.Output_Adapter (Pins);

   package On_PWM is new Keel.Device.PWM.Bus_Adapter
     (Keel.PWM.RP2350.Output, Keel.PWM.RP2350.Set_Level,
      Keel.PWM.RP2350.Setting_Of);

   package Screen_SPI is new Keel.Device.ST7789.SPI (Timer);
   package CAN_SPI is new Keel.Device.MCP2515.SPI (Timer);
   package Motors is new Keel.Device.TB6612.Motor (Max_Step => 25);

   TFT : aliased SPI.Device (SPI.SPI1, CS => 13);
   TFT_Handle : aliased On_Spi.Device (TFT'Access);
   DC : aliased GPIO.Output_Pin (9);
   RST : aliased GPIO.Output_Pin (8);
   DC_Line : aliased As_Lines.Line (DC'Access);
   RST_Line : aliased As_Lines.Line (RST'Access);
   Screen : Screen_SPI.Screen
     (TFT_Handle'Access, DC_Line'Access, RST_Line'Access);

   CAN_Chip : aliased SPI.Device (SPI.SPI0, CS => 17);
   CAN_Handle : aliased On_Spi.Device (CAN_Chip'Access);
   CAN : CAN_SPI.Controller (CAN_Handle'Access);

   Drive : aliased Keel.PWM.RP2350.Output (2);
   Drive_Handle : aliased On_PWM.Device (Drive'Access);
   IN1 : aliased GPIO.Output_Pin (3);
   IN2 : aliased GPIO.Output_Pin (4);
   STBY : aliased GPIO.Output_Pin (5);
   IN1_Line : aliased As_Lines.Line (IN1'Access);
   IN2_Line : aliased As_Lines.Line (IN2'Access);
   STBY_Line : aliased As_Lines.Line (STBY'Access);
   Motor : Motors.Motor
     (IN1_Line'Access, IN2_Line'Access, STBY_Line'Access,
      Drive_Handle'Access);
end Rig;
