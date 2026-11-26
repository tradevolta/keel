--  SPDX-License-Identifier: Apache-2.0
--  A device controller and the host on the other side of the cable,
--  as one model. The device side is Keel.USB's controller signature;
--  the host side runs control, bulk and interrupt transfers the way
--  a host controller does, packet by packet, calling Pump (the
--  device's main loop) between packets. Every control transfer is
--  kept, for the capture file.
with Keel.USB; use Keel.USB;

package USB_Model is
   type Controller is limited private;

   --  The device's side
   procedure Poll (C : in out Controller; E : out Event);
   procedure Open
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

   --  The host's side
   type Pump_Procedure is access procedure;

   procedure Bus_Reset (C : in out Controller);

   type Result is (Ack, Stalled, No_Answer);

   --  A control transfer. Data goes out in the data stage if S is
   --  host to device; Back has what came in if it is device to host.
   procedure Control
     (C      : in out Controller;
      Pump   : Pump_Procedure;
      S      : Setup_Packet;
      Data   : Byte_Array;
      Back   : out Byte_Array;
      Last   : out Integer;
      Answer : out Result);

   --  One packet from an IN endpoint, if one is queued (else NAK)
   procedure Read_Packet
     (C : in out Controller; N : Endpoint_Number;
      Data : out Byte_Array; Last : out Integer; Got : out Boolean);

   --  One packet to an OUT endpoint, if it is armed (else NAK)
   procedure Write_Packet
     (C : in out Controller; N : Endpoint_Number; Data : Byte_Array;
      Accepted : out Boolean);

   function Connected (C : Controller) return Boolean;
   function Address_Of (C : Controller) return Device_Address;
   function Is_Open (C : Controller; E : Endpoint) return Boolean;
   function Is_Stalled (C : Controller; E : Endpoint) return Boolean;
   function Packets_Of_Last_Transfer (C : Controller) return Natural;

   --  Every control transfer so far, for the capture
   type Transfer_Record is record
      Setup   : Setup_Bytes;
      Data    : Byte_Array (0 .. 1023);
      Length  : Natural;
      Answer  : Result;
      Address : Device_Address;
   end record;
   type Transfer_Log is array (1 .. 64) of Transfer_Record;

   procedure Transfers
     (C : Controller; Log : out Transfer_Log; Last : out Natural);

private
   type Event_Queue is array (1 .. 64) of Event;
   type Packet is record
      Bytes : Byte_Array (0 .. 63) := [others => 0];
      Count : Natural := 0;
      Full  : Boolean := False;
   end record;
   type Endpoint_Flags is array (Endpoint_Number, Direction) of Boolean;
   type Packets is array (Endpoint_Number) of Packet;

   type Controller is limited record
      Queue      : Event_Queue;
      Queued     : Natural := 0;
      In_Packet  : Packets;
      Out_Packet : Packets;
      Armed      : Endpoint_Flags := [others => [others => False]];
      Opened     : Endpoint_Flags := [others => [others => False]];
      Stalled    : Endpoint_Flags := [others => [others => False]];
      Address    : Device_Address := 0;
      Up         : Boolean := False;
      Log        : Transfer_Log;
      Logged     : Natural := 0;
      Last_Count : Natural := 0;
   end record;
end USB_Model;
