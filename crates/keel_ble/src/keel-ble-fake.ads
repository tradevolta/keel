--  SPDX-License-Identifier: Apache-2.0
--  Keel.BLE.Fake (experimental): a host HCI controller. It answers
--  the commands the spike peripheral sends, records advertising
--  data, and lets a test inject a connection and ATT PDUs.
with Interfaces; use Interfaces;
with Keel.BLE.Transport;

package Keel.BLE.Fake is

   Depth : constant := 8;

   type Fake_Handle is new Keel.BLE.Transport.Transport_Handle with private;

   overriding procedure Open
     (T : in out Fake_Handle; Stat : out BLE_Status);
   overriding procedure Close
     (T : in out Fake_Handle; Stat : out BLE_Status);
   overriding procedure Send
     (T : in out Fake_Handle; Packet : Byte_Array; Stat : out BLE_Status);
   overriding procedure Receive
     (T : in out Fake_Handle; Packet : out Byte_Array; Got : out Natural;
      Stat : out BLE_Status);
   overriding procedure Service
     (T : in out Fake_Handle; Stat : out BLE_Status);

   function Is_Advertising (T : Fake_Handle) return Boolean;
   function Adv_Data_Of (T : Fake_Handle) return Byte_Array;
   function Adv_Used_Of (T : Fake_Handle) return Natural;
   function Last_Opcode_Of (T : Fake_Handle) return Unsigned_16;
   function Commands_Of (T : Fake_Handle) return Natural;

   --  After advertising is enabled, inject an LE connection as the
   --  peripheral role (Role = 1) with handle 0x0001.
   procedure Inject_Connection
     (T : in out Fake_Handle; Stat : out BLE_Status);

   --  Inject an ACL payload (already an L2CAP frame) from the peer
   procedure Inject_ACL
     (T : in out Fake_Handle; Payload : Byte_Array; Stat : out BLE_Status);

   --  Last ACL payload the host sent (L2CAP frame), for assertions
   function Last_ACL_Of (T : Fake_Handle) return Byte_Array;
   function Last_ACL_Len_Of (T : Fake_Handle) return Natural;

private
   type Packet_Buf is array (0 .. Keel.BLE.Transport.Max_Packet - 1) of Byte;
   type Slot is record
      Data : Packet_Buf := [others => 0];
      Len  : Natural := 0;
   end record;
   type Queue is array (0 .. Depth - 1) of Slot;

   type Fake_Handle is new Keel.BLE.Transport.Transport_Handle with record
      Q          : Queue := [others => <>];
      Head       : Natural := 0;
      Count      : Natural := 0;
      Advertising : Boolean := False;
      Connected  : Boolean := False;
      Adv        : Byte_Array (0 .. 30) := [others => 0];
      Adv_Used   : Natural := 0;
      Last_Op    : Unsigned_16 := 0;
      Commands   : Natural := 0;
      Last_ACL   : Packet_Buf := [others => 0];
      Last_ACL_N : Natural := 0;
      Addr       : BD_Addr := [16#02#, 16#4B#, 16#45#, 16#45#, 16#4C#, 16#01#];
   end record;
end Keel.BLE.Fake;
