--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.One_Wire_Bus (experimental): a 1-Wire bus as a handle,
--  after nanoFramework's nanoFramework.Device.OneWire.OneWireHost.
--  TouchReset is Reset, TouchBit is Touch_Bit, WriteByte and ReadByte
--  are Write_Byte and Read_Byte, and FindFirstDevice/FindNextDevice
--  are Find_Next with a Search_State. A binding
--  (Keel.Device.DS18B20.One_Wire, ...) takes a One_Wire_Handle'Class
--  and never names a chip; the generic child Bus_Adapter makes one
--  from any bus that matches Keel.OneWire.Bus_Signature: the RP2350's
--  PIO bus (Keel.OneWire.RP2350), the processor-timed
--  Keel.OneWire.Bit_Bang, or the host's Keel.OneWire.Fake.
--
--  Nothing here is new protocol: bytes, Match/Skip ROM and the ROM
--  search (Analog Devices application note 187) are
--  Keel.OneWire.Protocol's, and the CRC-8 (application note 27) is
--  Keel.OneWire.CRC8, proved equal to its definition.
--
--  Every call reports a Keel.Device.Status: Ok, Not_Open, or Io_Error
--  with the bus's own Keel.OneWire.Status in Last_Bus_Status
--  (No_Device: nothing answered the reset; CRC_Error, Bus_Low,
--  Timeout). Not tasking-safe: a bus and its devices belong to one
--  task.
with Keel.OneWire;
with Keel.OneWire.Protocol;

package Keel.Device.One_Wire_Bus
  with SPARK_Mode => Off
is
   subtype Byte is Keel.OneWire.Byte;
   subtype Byte_Array is Keel.OneWire.Byte_Array;
   subtype ROM_Code is Keel.OneWire.ROM_Code;

   type One_Wire_Handle is abstract tagged limited private;

   --  TouchReset: the reset pulse. Present: a device answered it.
   procedure Reset
     (H : in out One_Wire_Handle;
      Present : out Boolean;
      Stat : out Keel.Device.Status) is abstract;

   --  TouchBit: one time slot. Writing True lets the line go, and
   --  Got is what the devices left on it (a read); False holds it
   --  low.
   procedure Touch_Bit
     (H : in out One_Wire_Handle;
      Bit : Boolean;
      Got : out Boolean;
      Stat : out Keel.Device.Status) is abstract;

   --  A read slot
   procedure Read_Bit
     (H : in out One_Wire_Handle'Class; Bit : out Boolean;
      Stat : out Keel.Device.Status);

   --  Bytes, least significant bit first
   procedure Write_Byte
     (H : in out One_Wire_Handle'Class; Value : Byte;
      Stat : out Keel.Device.Status);
   procedure Read_Byte
     (H : in out One_Wire_Handle'Class; Value : out Byte;
      Stat : out Keel.Device.Status);
   procedure Write
     (H : in out One_Wire_Handle'Class; Data : Byte_Array;
      Stat : out Keel.Device.Status);
   procedure Read
     (H : in out One_Wire_Handle'Class; Data : out Byte_Array;
      Stat : out Keel.Device.Status);

   --  Reset, then Match ROM (one device) or Skip ROM (all of them)
   procedure Select_Device
     (H : in out One_Wire_Handle'Class; ROM : ROM_Code;
      Stat : out Keel.Device.Status);
   procedure Select_All
     (H : in out One_Wire_Handle'Class; Stat : out Keel.Device.Status);

   --  The ROM search: start with Fresh_Search and call Find_Next
   --  until Found is False. A found code has passed its CRC.
   type Search_State is private;
   Fresh_Search : constant Search_State;

   procedure Find_Next
     (H : in out One_Wire_Handle'Class;
      S : in out Search_State;
      ROM : out ROM_Code;
      Found : out Boolean;
      Stat : out Keel.Device.Status);

   function Is_Open (H : One_Wire_Handle'Class) return Boolean;
   --  The bus result behind the last Io_Error
   function Last_Bus_Status
     (H : One_Wire_Handle'Class) return Keel.OneWire.Status;

private
   type One_Wire_Handle is abstract tagged limited record
      Opened : Boolean := False;
      Last_Bus : Keel.OneWire.Status := Keel.OneWire.Ok;
   end record;

   --  The handle as a Keel.OneWire.Bus_Signature, so the proved
   --  protocol runs on it unchanged
   procedure Wire_Reset
     (H : in out One_Wire_Handle'Class; Present : out Boolean;
      Stat : out Keel.OneWire.Status);
   procedure Wire_Touch
     (H : in out One_Wire_Handle'Class; Bit : Boolean;
      Got : out Boolean; Stat : out Keel.OneWire.Status);

   package Wire is new Keel.OneWire.Bus_Signature
     (One_Wire_Handle'Class, Wire_Reset, Wire_Touch);
   package Proto is new Keel.OneWire.Protocol (Wire);

   type Search_State is record
      S : Proto.Search_State := Proto.Fresh_Search;
   end record;
   Fresh_Search : constant Search_State := (S => Proto.Fresh_Search);
end Keel.Device.One_Wire_Bus;
