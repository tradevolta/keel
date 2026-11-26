--  SPDX-License-Identifier: Apache-2.0
--  The board's USB device controller, with a body for each board:
--  Keel.USB.RP2350 on the Pico 2 W, Keel.USB.STM32G4 on the NUCLEO.
--  Each chip has one controller, so Controller holds nothing; the
--  body passes every call to the driver.
with Keel;     use Keel;
with Keel.USB; use Keel.USB;

package USB_Port is
   type Controller is limited null record;

   --  Clocks, reset and the controller's own setup. The device
   --  stays away from the bus until the stack's Start.
   procedure Open (Stat : out Status);

   --  "USBCTRL, full speed, micro-USB"
   function Name return String;

   procedure Poll (C : in out Controller; E : out Event);
   procedure Open_Endpoint
     (C : in out Controller; E : Endpoint; Kind : Transfer_Type;
      Size : Packet_Length);
   procedure Send
     (C : in out Controller; N : Endpoint_Number; Data : Byte_Array);
   procedure Arm (C : in out Controller; N : Endpoint_Number);
   procedure Take
     (C : in out Controller; N : Endpoint_Number;
      Data : out Byte_Array; Count : out Packet_Length);
   procedure Stall (C : in out Controller; E : Endpoint; On : Boolean);
   procedure Set_Address (C : in out Controller; A : Device_Address);
   procedure Connect (C : in out Controller; On : Boolean);

   --  For the "usb" command: the last SOF's frame number, bus
   --  errors seen, and the line state (0 SE0, 1 J, 2 K)
   function Frame return Natural;
   function Errors return Natural;
   function Line_State return Natural;

   package Signature is new Keel.USB.Controller_Signature
     (Controller, Poll, Open_Endpoint, Send, Arm, Take, Stall,
      Set_Address, Connect);
end USB_Port;
