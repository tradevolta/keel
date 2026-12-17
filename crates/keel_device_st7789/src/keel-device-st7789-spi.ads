--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.ST7789.SPI (experimental): an ST7789 panel on any
--  Keel.Device.SPI_Bus device, with its D/CX and reset pins as
--  Keel.GPIO.Lines outputs (a Keel.Device.GPIO pin through
--  Keel.Device.GPIO.Lines_View, or a chip's own pin through
--  Keel.GPIO.Output_Adapter). Everything that talks to the panel is
--  Keel.Drivers.ST7789, run on the handle through
--  Keel.Device.SPI_Bus.Device_View, so the handle's bus must be able
--  to hold the chip select (Acquire); otherwise Open says
--  Not_Supported.
--
--  A generic over the clock the driver waits on.
with Keel.DMA;
with Keel.GPIO.Lines;
with Keel.Time;
with Keel.Device.SPI_Bus;
private with Keel.Drivers.ST7789;
private with Keel.Device.SPI_Bus.Device_View;
private with Keel.GPIO.Output_Signature;

generic
   with package Timer is new Keel.Time.Clock_Signature (<>);
package Keel.Device.ST7789.SPI
  with SPARK_Mode => Off
is
   package Lines renames Keel.GPIO.Lines;

   type Screen
     (Device : not null access Keel.Device.SPI_Bus.SPI_Handle'Class;
      DC     : not null access Lines.Output_Line'Class;
      RST    : not null access Lines.Output_Line'Class)
   is limited private;

   --  Reset the panel and set it up for T. Not_Open: the handle
   --  isn't open. Not_Supported: the handle can't hold the chip
   --  select. In_Use: another device holds the bus.
   procedure Open
     (S : in out Screen; T : Rotation := 0; Stat : out Status);
   function Is_Open (S : Screen) return Boolean;
   function Rotation_Of (S : Screen) return Rotation;

   --  Fill W with Ink, sent by the processor
   procedure Fill
     (S : in out Screen; W : Window; Ink : Pixel; Stat : out Status);

   --  Start the DMA sending W's pixels from From (at least
   --  2 * Pixels (W) bytes), and return at once. Not_Supported: the
   --  bus has no DMA stream. Finish_Window waits for the last pixel.
   procedure Start_Window
     (S : in out Screen; W : Window; From : Keel.DMA.Region;
      Stat : out Status);
   procedure Finish_Window
     (S : in out Screen; Done : out Keel.DMA.Receipt;
      Stat : out Status);
   function Is_Streaming (S : Screen) return Boolean;

private
   procedure Set_Line
     (L : in out Lines.Output_Line'Class; To : Keel.GPIO.Level);
   package Pins is new Keel.GPIO.Output_Signature
     (Lines.Output_Line'Class, Set_Line);
   package Driver is new Keel.Drivers.ST7789
     (Keel.Device.SPI_Bus.Device_View.Signature, Pins, Timer);

   type Screen
     (Device : not null access Keel.Device.SPI_Bus.SPI_Handle'Class;
      DC     : not null access Lines.Output_Line'Class;
      RST    : not null access Lines.Output_Line'Class)
   is limited record
      Panel : Driver.Panel;
   end record;
end Keel.Device.ST7789.SPI;
