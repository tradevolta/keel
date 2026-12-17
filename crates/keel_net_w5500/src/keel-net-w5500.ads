--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.W5500 (experimental): a Keel.Net backend for the WIZnet
--  W5500 hardwired TCP/IP chip (eight sockets, 32 KB of buffer) on any
--  Keel.Device SPI handle, mode 0 or 3. Each socket of the chip is one
--  slot. The frame, buffer split and pointer arithmetic are proved in
--  Keel.Net.W5500_Frames. When the SPI handle can hold its chip select
--  (Acquire), a frame's header and data go as two transfers and the
--  data straight from the caller's array; otherwise each frame is
--  copied behind its header, 256 data bytes at a time.
--
--  Phase 1: static addressing only (DHCP is Not_Supported). The MAC
--  address must be set before Open. Register numbers are from the
--  W5500 Datasheet v1.1.0.
with Keel.Time;
with Keel.Device.SPI_Bus;
with Keel.Net.Backend;      use Keel.Net.Backend;
with Keel.Net.W5500_Frames; use Keel.Net.W5500_Frames;
with Interfaces;

package Keel.Net.W5500 is

   type MAC_Address is array (1 .. 6) of Byte;

   type W5500_Handle
     (Bus : not null access Keel.Device.SPI_Bus.SPI_Handle'Class)
   is new Backend_Handle with private;

   --  SHAR; must be set before Open. In_Use when open.
   procedure Set_Hardware_Address
     (N : in out W5500_Handle; MAC : MAC_Address; Stat : out Net_Status);
   --  Sn_RXBUF_SIZE and Sn_TXBUF_SIZE, written at Open. Invalid_Config:
   --  more than 16 KB a direction. In_Use when open.
   procedure Set_Buffer_Split
     (N : in out W5500_Handle; Rx, Tx : Split; Stat : out Net_Status);

   --  Reset the chip (MR.RST), check VERSIONR is 16#04# (Io_Error if
   --  not: wiring or another chip), write the addresses and the buffer
   --  split. Not_Supported: DHCP. Invalid_Config: no MAC address set.
   --  Not_Open: the SPI handle is not open.
   overriding procedure Open
     (N : in out W5500_Handle; Config : Settings; Stat : out Net_Status);
   overriding procedure Close (N : in out W5500_Handle; Stat : out Net_Status);
   --  Read the link (PHYCFGR.LNK) and move every socket's bytes
   overriding procedure Poll
     (N : in out W5500_Handle; Now : Keel.Time.Time; Stat : out Net_Status);

   overriding procedure Acquire_Slot
     (B : in out W5500_Handle; Kind : Transport;
      Slot : out Socket_Slot; Stat : out Net_Status);
   overriding procedure Release_Slot
     (B : in out W5500_Handle; Slot : Valid_Slot; Stat : out Net_Status);
   overriding procedure Start_Connect
     (B : in out W5500_Handle; Slot : Valid_Slot;
      To : IPv4_Address; Port : Port_Number; Stat : out Net_Status);
   overriding procedure Start_Listen
     (B : in out W5500_Handle; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status);
   overriding procedure Bind_UDP
     (B : in out W5500_Handle; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status);
   overriding procedure Start_Close
     (B : in out W5500_Handle; Slot : Valid_Slot; Stat : out Net_Status);
   overriding procedure Slot_State
     (B : in out W5500_Handle; Slot : Valid_Slot;
      State : out Socket_State; Reason : out Net_Status);
   overriding procedure Pull
     (B : in out W5500_Handle; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural; Stat : out Net_Status);
   overriding procedure Push
     (B : in out W5500_Handle; Slot : Valid_Slot;
      From : Byte_Array; Sent : out Natural; Stat : out Net_Status);
   overriding procedure Pending_Datagram
     (B : in out W5500_Handle; Slot : Valid_Slot; Size : out Natural);
   overriding procedure Pull_Datagram
     (B : in out W5500_Handle; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural;
      From : out IPv4_Address; Port : out Port_Number;
      Stat : out Net_Status);
   overriding procedure Push_Datagram
     (B : in out W5500_Handle; Slot : Valid_Slot;
      Data : Byte_Array; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status);

   --  Local ports for outgoing TCP come from the dynamic range of
   --  RFC 6335 section 6, 49152 .. 65535, in turn
   First_Dynamic_Port : constant := 49_152;

private
   type Phase is (Idle, Opened, Listening, Connecting, Connected,
                  Closing_Here);

   type Socket_Info is record
      Used      : Boolean := False;
      Kind      : Transport := TCP;
      Step      : Phase := Idle;
      Send_Busy : Boolean := False;
   end record;
   type Socket_Table is array (Socket_Number) of Socket_Info;

   type W5500_Handle
     (Bus : not null access Keel.Device.SPI_Bus.SPI_Handle'Class)
   is new Backend_Handle with record
      MAC       : MAC_Address := [others => 0];
      Rx_Split  : Split := Default_Split;
      Tx_Split  : Split := Default_Split;
      Sockets   : Socket_Table;
      Next_Port : Interfaces.Unsigned_16 := First_Dynamic_Port;
   end record;
end Keel.Net.W5500;
