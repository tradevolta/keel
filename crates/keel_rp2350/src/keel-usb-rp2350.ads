--  SPDX-License-Identifier: Apache-2.0
--  Keel.USB on the RP2350: USBCTRL as a full-speed device on the
--  Pico 2 W's micro-USB socket (datasheet 12.7). Endpoints are
--  single-buffered, 64 bytes each in the controller's DPSRAM; the
--  driver tracks each endpoint's data PID. Polled: Poll reads
--  SIE_STATUS and BUFF_STATUS, and no interrupt is enabled.
package Keel.USB.RP2350 is
   type Controller is limited private;

   --  Reset USBCTRL, clear its DPSRAM, take the PHY out of
   --  isolation and make it a device, pull-up off. clk_usb must run
   --  at 48 MHz, and clk_sys faster than it (erratum RP2350-E12):
   --  Not_Supported otherwise.
   procedure Open (C : in out Controller; Result : out Status)
     with Post => Is_Open (C) = (Result = Ok);
   function Is_Open (C : Controller) return Boolean;

   --  The operations of Keel.USB.Controller_Signature
   procedure Poll (C : in out Controller; E : out Event)
     with Pre => Is_Open (C);
   procedure Open
     (C    : in out Controller;
      E    : Endpoint;
      Kind : Transfer_Type;
      Size : Packet_Length)
     with Pre => Is_Open (C);
   procedure Send
     (C : in out Controller; N : Endpoint_Number; Data : Byte_Array)
     with Pre => Is_Open (C) and then Data'Length <= Max_Packet;
   procedure Arm (C : in out Controller; N : Endpoint_Number)
     with Pre => Is_Open (C);
   procedure Take
     (C     : in out Controller;
      N     : Endpoint_Number;
      Data  : out Byte_Array;
      Count : out Packet_Length)
     with Pre => Is_Open (C) and then Data'Length >= Max_Packet;
   procedure Stall (C : in out Controller; E : Endpoint; On : Boolean)
     with Pre => Is_Open (C);
   procedure Set_Address (C : in out Controller; A : Device_Address)
     with Pre => Is_Open (C);
   procedure Connect (C : in out Controller; On : Boolean)
     with Pre => Is_Open (C);

   --  For the shell: the frame number of the last SOF, 0 to 2047,
   --  which counts once a millisecond while a host is there; the
   --  bus errors seen (CRC, bit stuffing, timeouts, data sequence);
   --  and the D+ and D- line state, 1 (J) when idle at full speed
   function Frame (C : Controller) return Natural;
   function Errors (C : Controller) return Natural;
   function Line_State (C : Controller) return Natural;
private
   type Controller is limited null record;
end Keel.USB.RP2350;
