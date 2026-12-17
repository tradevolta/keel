--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.Backend (experimental): what every backend provides (the
--  primitives below, section 4.3 of docs/design/iot-networking.md)
--  and what they share: a table of socket slots, each bound to the
--  two buffers its socket's caller owns (decision 3). Service, called
--  from a backend's Poll, is the only place the backend fills a
--  receive buffer or empties a send buffer.
--
--  Not in SPARK: a slot keeps access values to its caller's buffers.
--  The ring arithmetic over them is Keel.Net.Rings, which is proved.
--  A buffer must outlive its socket; Buffer_Access being a named
--  access type, the compiler checks that it is declared at library
--  level (no run-time accessibility check, no exception).
with Keel.Net.Rings;

package Keel.Net.Backend is

   --  The W5500 has eight hardware sockets (W5500 datasheet v1.1.0,
   --  section 1); every backend offers at most this many.
   Max_Slots : constant := 8;
   type Socket_Slot is range 0 .. Max_Slots;
   No_Slot : constant Socket_Slot := 0;
   subtype Valid_Slot is Socket_Slot range 1 .. Max_Slots;

   type Transport is (TCP, UDP);

   type Socket_State is
     (Closed, Opening, Listening, Connecting, Connected, Closing, Failed);

   type Buffer_Access is access all Byte_Array;

   --  A UDP datagram sits in a socket's ring behind this header:
   --  length (2 bytes), address (4), port (2)
   Datagram_Header : constant := 8;

   type Backend_Handle is abstract new Net_Handle with private;

   --  The hardware primitives. A slot number is the backend's own.
   procedure Acquire_Slot
     (B : in out Backend_Handle; Kind : Transport;
      Slot : out Socket_Slot; Stat : out Net_Status) is abstract;
   procedure Release_Slot
     (B : in out Backend_Handle; Slot : Valid_Slot;
      Stat : out Net_Status) is abstract;

   procedure Start_Connect
     (B : in out Backend_Handle; Slot : Valid_Slot;
      To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status) is abstract;
   procedure Start_Listen
     (B : in out Backend_Handle; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status) is abstract;
   procedure Bind_UDP
     (B : in out Backend_Handle; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status) is abstract;
   procedure Start_Close
     (B : in out Backend_Handle; Slot : Valid_Slot;
      Stat : out Net_Status) is abstract;

   --  The slot's state as the hardware sees it; Reason says why when
   --  Failed (Connection_Refused, Connection_Reset, Timeout), else Ok.
   --  In out: asking may take a bus transfer.
   procedure Slot_State
     (B : in out Backend_Handle; Slot : Valid_Slot;
      State : out Socket_State; Reason : out Net_Status) is abstract;

   --  TCP bytes: Pull takes up to Into'Length received bytes, Push
   --  hands up to From'Length bytes to send; Got and Sent count from
   --  the first index.
   procedure Pull
     (B : in out Backend_Handle; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural;
      Stat : out Net_Status) is abstract;
   procedure Push
     (B : in out Backend_Handle; Slot : Valid_Slot;
      From : Byte_Array; Sent : out Natural;
      Stat : out Net_Status) is abstract;

   --  UDP: the size of the next received datagram, 0 if none; take
   --  it (a datagram larger than Into is cut to Into'Length and the
   --  rest dropped); send one (Would_Block: no room yet).
   procedure Pending_Datagram
     (B : in out Backend_Handle; Slot : Valid_Slot;
      Size : out Natural) is abstract;
   procedure Pull_Datagram
     (B : in out Backend_Handle; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural;
      From : out IPv4_Address; Port : out Port_Number;
      Stat : out Net_Status) is abstract;
   procedure Push_Datagram
     (B : in out Backend_Handle; Slot : Valid_Slot;
      Data : Byte_Array; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status) is abstract;

   --  Shared by the backends. Service moves bytes between every
   --  bound slot and its buffers; a backend's Poll calls it.
   procedure Service (B : in out Backend_Handle'Class);

   --  For backends: what Net_Handle's getters report. Mark_Closed
   --  also forgets every slot.
   procedure Mark_Open (B : in out Backend_Handle'Class; Config : Settings);
   procedure Mark_Closed (B : in out Backend_Handle'Class);
   procedure Set_Link_State
     (B : in out Backend_Handle'Class; Link : Link_State;
      Address : IPv4_Address);

   --  Used by Keel.Net.Sockets
   procedure Open_Slot
     (B : in out Backend_Handle'Class; Kind : Transport;
      Rx, Tx : Buffer_Access; Slot : out Socket_Slot;
      Stat : out Net_Status);
   procedure Close_Slot
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      Stat : out Net_Status);
   procedure Connect_Slot
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      To : IPv4_Address; Port : Port_Number; Stat : out Net_Status);
   procedure Listen_Slot
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      Port : Port_Number; Stat : out Net_Status);
   procedure Bind_Slot
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      Port : Port_Number; Stat : out Net_Status);
   procedure Slot_Read
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      Data : out Byte_Array; Got : out Natural; Stat : out Net_Status)
     with Post => Got <= Data'Length and then (if Stat /= Ok then Got = 0);
   procedure Slot_Write
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      Data : Byte_Array; Sent : out Natural; Stat : out Net_Status)
     with Post => Sent <= Data'Length
                  and then (if Stat /= Ok then Sent = 0);
   procedure Slot_Send_To
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      Data : Byte_Array; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status);
   procedure Slot_Receive_From
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      Data : out Byte_Array; Got : out Natural;
      From : out IPv4_Address; Port : out Port_Number;
      Stat : out Net_Status)
     with Post => Got <= Data'Length and then (if Stat /= Ok then Got = 0);

   function Is_Bound
     (B : Backend_Handle'Class; Slot : Socket_Slot) return Boolean;
   function State_Of
     (B : Backend_Handle'Class; Slot : Socket_Slot) return Socket_State;
   function Available_Of
     (B : Backend_Handle'Class; Slot : Socket_Slot) return Natural;
   function Space_Of
     (B : Backend_Handle'Class; Slot : Socket_Slot) return Natural;

private
   type Slot_Entry is record
      Bound   : Boolean := False;
      Kind    : Transport := TCP;
      State   : Socket_State := Closed;
      Reason  : Net_Status := Ok;
      Rx, Tx  : Buffer_Access;
      Rx_Ring : Keel.Net.Rings.Ring;
      Tx_Ring : Keel.Net.Rings.Ring;
   end record;

   type Slot_Table is array (Valid_Slot) of Slot_Entry;

   type Backend_Handle is abstract new Net_Handle with record
      Slots : Slot_Table;
   end record;
end Keel.Net.Backend;
