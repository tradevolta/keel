--  SPDX-License-Identifier: Apache-2.0
--  Keel.Bus.I2C on the host: one simulated bus and the devices on
--  it. A device is either a register file, which works the way most
--  sensors do (the first byte written sets a register pointer, then
--  bytes are written or read from there up), or a model the test
--  writes as two procedures. Every transfer is logged. A fault can
--  be injected: a target that holds SDA low, as one does when the
--  controller stopped in the middle of its byte, until the bus
--  clear's clocks let it go. The bus keeps time as the hardware
--  would spend it, nine bit times a byte at the bus rate: a computed
--  figure, not a measurement.
package Keel.Bus.I2C.Fake is
   type Controller is limited record
      Rate : Bus_Rate := 100_000;
   end record;

   --  Rate defaults to 100 kHz
   procedure Open (Bus : in out Controller; Rate : Bus_Rate := 100_000);

   procedure Write
     (Bus  : in out Controller;
      To   : Device_Address;
      Data : Byte_Array;
      Stat : out Status);
   procedure Read
     (Bus  : in out Controller;
      From : Device_Address;
      Data : out Byte_Array;
      Stat : out Status);
   procedure Write_Read
     (Bus     : in out Controller;
      To      : Device_Address;
      Command : Byte_Array;
      Data    : out Byte_Array;
      Stat    : out Status);

   package Signature is new Controller_Signature
     (Controller, Write, Read, Write_Read);

   --  A device the test writes. Ack False: the device didn't
   --  acknowledge its address, as a busy SHT4x does.
   type Writer is access procedure
     (Addr : Device_Address; Data : Byte_Array; Ack : out Boolean);
   type Reader is access procedure
     (Addr : Device_Address; Data : out Byte_Array; Ack : out Boolean);

   procedure Attach_Registers (Addr : Device_Address);
   procedure Attach_Model
     (Addr : Device_Address; On_Write : Writer; On_Read : Reader);
   procedure Detach (Addr : Device_Address);

   --  A register file's contents
   procedure Poke (Addr : Device_Address; Reg : Byte; Data : Byte_Array);
   function Peek (Addr : Device_Address; Reg : Byte) return Byte;

   --  The fault: a target holding SDA low for Clocks more SCL clocks.
   --  Every transfer fails with Bus_Stuck until they are given.
   procedure Hold_SDA (Clocks : Positive);
   function SDA_Held return Boolean;

   --  The lines, for Keel.Bus.I2C.Clear: what a chip driver lends
   procedure Pull_SCL (Low : Boolean);
   procedure Pull_SDA (Low : Boolean);
   function SCL_High return Boolean;
   function SDA_High return Boolean;
   procedure Wait_Half;

   --  The log: each transfer's kind, address, bytes and result
   type Kind is (W, R, WR);
   type Entry_Record is record
      What  : Kind := W;
      Addr  : Device_Address := 16#08#;
      Out_N : Natural := 0;
      In_N  : Natural := 0;
      Stat  : Status := Ok;
   end record;
   Log_Size : constant := 64;
   function Log_Length return Natural;
   function Log_Entry (N : Positive) return Entry_Record
     with Pre => N <= Log_Length;

   --  What the bus has done since Reset_Bus
   type Counts is record
      Transfers : Natural := 0;
      Bytes     : Natural := 0;
      Busy_ns   : Long_Long_Integer := 0;
      --  SCL rising edges driven by hand: a bus clear's clocks and
      --  its STOP
      Clocks    : Natural := 0;
   end record;
   function Statistics return Counts;

   --  No devices, no fault, an empty log, counts at zero
   procedure Reset_Bus;
end Keel.Bus.I2C.Fake;
