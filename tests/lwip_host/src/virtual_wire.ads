--  SPDX-License-Identifier: Apache-2.0
--  An in-memory Ethernet segment with two ports, A and B. Each port
--  is a Keel.Net.Link: a frame sent on one port is queued for the
--  other, which takes it with Receive_Frame. Frames can be dropped
--  or delayed, and each port's carrier can be taken down.
with Keel.Net;      use Keel.Net;
with Keel.Net.Link; use Keel.Net.Link;

package Virtual_Wire is

   Queue_Depth : constant := 64;

   type Port_Id is (Port_A, Port_B);

   type Wire_Port (Id : Port_Id) is new Link_Handle with private;

   overriding procedure Send_Frame
     (L : in out Wire_Port; Frame : Byte_Array; Stat : out Net_Status);
   overriding procedure Receive_Frame
     (L : in out Wire_Port; Frame : out Byte_Array; Got : out Natural;
      Stat : out Net_Status);
   overriding function Hardware_Address_Of (L : Wire_Port) return MAC_Address;
   overriding function Is_Up (L : Wire_Port) return Boolean;

   procedure Reset;
   procedure Set_Up (P : Port_Id; Up : Boolean);
   procedure Set_MAC (P : Port_Id; MAC : MAC_Address);

   --  Drop every Nth frame sent (0: drop none)
   procedure Drop_Every (N : Natural);

   --  Hold frames in flight until Release_Held (delayed delivery)
   procedure Hold (On : Boolean);
   procedure Release_Held;

   function Sent_Count (P : Port_Id) return Natural;
   function Dropped_Count return Natural;
   --  Frames of EtherType (e.g. 16#0806# ARP, 16#0800# IPv4) sent by P
   function Sent_Of_Type (P : Port_Id; Ether_Type : Natural) return Natural;

private
   type Wire_Port (Id : Port_Id) is new Link_Handle with null record;
end Virtual_Wire;
