--  SPDX-License-Identifier: Apache-2.0
--  The board's sensor bus, as the drivers want it: a controller
--  type and the three transfers, packed into Signature. There is
--  one bus, so Handle carries nothing and Port is the only one. The
--  body is the board's: I2C0 on the Pico, I2C1 on the NUCLEO.
with Keel;
with Keel.Bus.I2C;  use Keel.Bus.I2C;

package Sensor_Bus is
   type Handle is limited null record;
   Port : Handle;

   Rate : constant Bus_Rate := 400_000;

   --  Take the pins and start the controller at Rate
   procedure Open (Result : out Keel.Status);
   function Is_Open return Boolean;

   procedure Write
     (Bus  : in out Handle;
      To   : Device_Address;
      Data : Byte_Array;
      Stat : out Status);
   procedure Read
     (Bus  : in out Handle;
      From : Device_Address;
      Data : out Byte_Array;
      Stat : out Status);
   procedure Write_Read
     (Bus     : in out Handle;
      To      : Device_Address;
      Command : Byte_Array;
      Data    : out Byte_Array;
      Stat    : out Status);

   package Signature is new Controller_Signature
     (Handle, Write, Read, Write_Read);

   --  The nine-clock bus clear
   procedure Recover (Result : out Clear_Result; Clocks : out Natural);

   --  Leave a read from From unfinished after Bits data bits.
   --  Not_Supported: this board's driver can't.
   procedure Abandon
     (From : Device_Address; Bits : Natural; Result : out Keel.Status);

   --  "I2C0 on GP4/GP5, 400 kHz"
   function Name return String;
   --  The controller's register settings, as text
   function Timing return String;
   --  Transfers, failures, recoveries
   function Counts return String;
end Sensor_Bus;
