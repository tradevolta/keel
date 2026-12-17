--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.Fake: a network backend for host tests. Each slot has a
--  simulated peer: the test sends bytes as the peer (Peer_Send), takes
--  what the device sent (Peer_Take), closes or resets the connection,
--  connects to a listening slot, and exchanges UDP datagrams. A
--  connect completes, or is refused, on the next Poll. Set_Chunk
--  limits the bytes moved per primitive call, to exercise partial
--  reads and writes. Static addressing is ready at Open; DHCP gets
--  Fake_Lease on the first Poll.
with Keel.Time;
with Keel.Net.Backend; use Keel.Net.Backend;

package Keel.Net.Fake is

   Peer_Capacity : constant := 4096;
   Max_Datagram  : constant := 1472;
   Queue_Length  : constant := 4;

   Fake_Lease : constant IPv4_Address := [192, 168, 1, 50];

   type Network is new Backend_Handle with private;

   overriding procedure Open
     (N : in out Network; Config : Settings; Stat : out Net_Status);
   overriding procedure Close (N : in out Network; Stat : out Net_Status);
   overriding procedure Poll
     (N : in out Network; Now : Keel.Time.Time; Stat : out Net_Status);

   overriding procedure Acquire_Slot
     (B : in out Network; Kind : Transport;
      Slot : out Socket_Slot; Stat : out Net_Status);
   overriding procedure Release_Slot
     (B : in out Network; Slot : Valid_Slot; Stat : out Net_Status);
   overriding procedure Start_Connect
     (B : in out Network; Slot : Valid_Slot;
      To : IPv4_Address; Port : Port_Number; Stat : out Net_Status);
   overriding procedure Start_Listen
     (B : in out Network; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status);
   overriding procedure Bind_UDP
     (B : in out Network; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status);
   overriding procedure Start_Close
     (B : in out Network; Slot : Valid_Slot; Stat : out Net_Status);
   overriding procedure Slot_State
     (B : in out Network; Slot : Valid_Slot;
      State : out Socket_State; Reason : out Net_Status);
   overriding procedure Pull
     (B : in out Network; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural; Stat : out Net_Status);
   overriding procedure Push
     (B : in out Network; Slot : Valid_Slot;
      From : Byte_Array; Sent : out Natural; Stat : out Net_Status);
   overriding procedure Pending_Datagram
     (B : in out Network; Slot : Valid_Slot; Size : out Natural);
   overriding procedure Pull_Datagram
     (B : in out Network; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural;
      From : out IPv4_Address; Port : out Port_Number;
      Stat : out Net_Status);
   overriding procedure Push_Datagram
     (B : in out Network; Slot : Valid_Slot;
      Data : Byte_Array; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status);

   --  The test's side
   procedure Set_Chunk (N : in out Network; Bytes : Positive);
   procedure Set_Slots (N : in out Network; Count : Socket_Slot);
   procedure Refuse_Next_Connect (N : in out Network);
   procedure Set_Link (N : in out Network; Up : Boolean);

   procedure Peer_Send
     (N : in out Network; Slot : Valid_Slot; Data : Byte_Array);
   procedure Peer_Take
     (N : in out Network; Slot : Valid_Slot;
      Data : out Byte_Array; Got : out Natural);
   function Peer_Pending (N : Network; Slot : Valid_Slot) return Natural;
   procedure Peer_Close (N : in out Network; Slot : Valid_Slot);
   procedure Peer_Reset (N : in out Network; Slot : Valid_Slot);
   --  A client connects to a listening slot
   procedure Peer_Connect (N : in out Network; Slot : Valid_Slot);

   procedure Peer_Send_Datagram
     (N : in out Network; Slot : Valid_Slot; Data : Byte_Array;
      From : IPv4_Address; Port : Port_Number);
   procedure Peer_Take_Datagram
     (N : in out Network; Slot : Valid_Slot;
      Data : out Byte_Array; Got : out Natural;
      To : out IPv4_Address; Port : out Port_Number);

   function Remote_Of (N : Network; Slot : Valid_Slot) return IPv4_Address;
   function Remote_Port_Of (N : Network; Slot : Valid_Slot) return Port_Number;
   function Local_Port_Of (N : Network; Slot : Valid_Slot) return Port_Number;
   function Polls_Of (N : Network) return Natural;

private
   type Byte_Queue is record
      Data  : Byte_Array (0 .. Peer_Capacity - 1) := [others => 0];
      Count : Natural := 0;
   end record;

   type Datagram is record
      Size : Natural := 0;
      Data : Byte_Array (0 .. Max_Datagram - 1) := [others => 0];
      Addr : IPv4_Address := Any_Address;
      Port : Port_Number := 0;
   end record;
   type Datagram_Queue is array (1 .. Queue_Length) of Datagram;

   type Fake_Slot is record
      Used        : Boolean := False;
      Kind        : Transport := TCP;
      State       : Socket_State := Closed;
      Reason      : Net_Status := Ok;
      Remote      : IPv4_Address := Any_Address;
      Remote_Port : Port_Number := 0;
      Local_Port  : Port_Number := 0;
      To_Device   : Byte_Queue;
      From_Device : Byte_Queue;
      Peer_Closed : Boolean := False;
      Grams_In    : Datagram_Queue;
      In_Count    : Natural := 0;
      Grams_Out   : Datagram_Queue;
      Out_Count   : Natural := 0;
   end record;
   type Fake_Slots is array (Valid_Slot) of Fake_Slot;

   type Network is new Backend_Handle with record
      Peers       : Fake_Slots;
      Chunk       : Positive := Peer_Capacity;
      Hw_Slots    : Socket_Slot := Max_Slots;
      Refuse_Next : Boolean := False;
      Link_Up     : Boolean := True;
      Polls       : Natural := 0;
   end record;
end Keel.Net.Fake;
