--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.MCP2515.SPI (experimental): an MCP2515 on any
--  Keel.Device.SPI_Bus device, after nanoFramework's
--  Iot.Device.Mcp25xxx.Mcp2515. Everything that talks to the chip is
--  Keel.Drivers.MCP2515, run on the handle through
--  Keel.Device.SPI_Bus.Device_View, so the handle's bus must be able
--  to hold the chip select (Acquire).
--
--  A generic over the clock the driver waits on.
with Keel.Bus.CAN;
with Keel.Time;
with Keel.Device.SPI_Bus;
private with Keel.Drivers.MCP2515;
private with Keel.Device.SPI_Bus.Device_View;

generic
   with package Timer is new Keel.Time.Clock_Signature (<>);
package Keel.Device.MCP2515.SPI
  with SPARK_Mode => Off
is
   package CAN renames Keel.Bus.CAN;

   type Controller
     (Device : not null access Keel.Device.SPI_Bus.SPI_Handle'Class)
   is limited private;

   --  Reset the chip, set the bit timing for Bit_Rate from Crystal,
   --  and start it in Run. Not_Supported: no exact timing, or the
   --  handle can't hold the chip select. Io_Error: the chip never
   --  answered.
   procedure Open
     (C : in out Controller;
      Crystal : CAN.Clock_Hz;
      Bit_Rate : CAN.Bit_Rate;
      Stat : out Status;
      Run : CAN.Mode := CAN.Normal);
   function Is_Open (C : Controller) return Boolean;

   --  Load F into a free transmit buffer and request it. In_Use:
   --  all three buffers are waiting. Io_Error: the bus is off.
   procedure Send
     (C : in out Controller; F : CAN.Frame; Stat : out Status);

   --  The oldest frame waiting, if any; Got says whether there was
   procedure Receive
     (C : in out Controller; F : out CAN.Frame; Got : out Boolean;
      Stat : out Status);

   --  Error counters and flags
   procedure Check_Health
     (C : in out Controller; H : out CAN.Health; Stat : out Status);

   function Overruns_Of (C : Controller) return Natural;
   function Sent_Of (C : Controller) return Natural;
   function Received_Of (C : Controller) return Natural;

private
   package Driver is new Keel.Drivers.MCP2515
     (Keel.Device.SPI_Bus.Device_View.Signature, Timer);

   type Controller
     (Device : not null access Keel.Device.SPI_Bus.SPI_Handle'Class)
   is limited record
      Chip : Driver.Chip;
   end record;
end Keel.Device.MCP2515.SPI;
