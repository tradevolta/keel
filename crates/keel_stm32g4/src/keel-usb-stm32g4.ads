--  SPDX-License-Identifier: Apache-2.0
--  Keel.USB on the STM32G4: the USB full-speed device peripheral
--  (RM0440 Rev 9, chapter 45) on PA11 (D-) and PA12 (D+), its 48
--  MHz from HSI48 trimmed by the CRS to the host's SOF packets.
--  The NUCLEO-G474RE has no USB socket for the G474 itself (its USB
--  goes to the ST-LINK): PA11 and PA12 are pins 14 and 12 of CN10,
--  which a USB breakout cable reaches. Endpoints 0 to 6, single
--  buffered, 64 bytes each way. Polled.
package Keel.USB.STM32G4 is
   type Controller is limited private;

   --  The highest endpoint number the packet memory has room for
   Last_Endpoint : constant Endpoint_Number := 6;
   subtype Usable is Endpoint_Number range 0 .. Last_Endpoint;

   --  HSI48 and the CRS, the peripheral's clock, PA11 and PA12, the
   --  transceiver on, pull-up off. Timeout: HSI48 never became
   --  ready. In_Use: a pin has another owner (FDCAN1 uses the same
   --  two).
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
     with Pre => Is_Open (C) and then E.Number in Usable;
   procedure Send
     (C : in out Controller; N : Endpoint_Number; Data : Byte_Array)
     with Pre => Is_Open (C) and then N in Usable
                 and then Data'Length <= Max_Packet;
   procedure Arm (C : in out Controller; N : Endpoint_Number)
     with Pre => Is_Open (C) and then N in Usable;
   procedure Take
     (C     : in out Controller;
      N     : Endpoint_Number;
      Data  : out Byte_Array;
      Count : out Packet_Length)
     with Pre => Is_Open (C) and then N in Usable
                 and then Data'Length >= Max_Packet;
   procedure Stall (C : in out Controller; E : Endpoint; On : Boolean)
     with Pre => Is_Open (C) and then E.Number in Usable;
   procedure Set_Address (C : in out Controller; A : Device_Address)
     with Pre => Is_Open (C);
   procedure Connect (C : in out Controller; On : Boolean)
     with Pre => Is_Open (C);

   --  As on the RP2350: the last SOF's frame number, the bus errors
   --  seen, and the line state, 1 (J) when idle at full speed
   function Frame (C : Controller) return Natural;
   function Errors (C : Controller) return Natural;
   function Line_State (C : Controller) return Natural;
private
   type Controller is limited null record;
end Keel.USB.STM32G4;
