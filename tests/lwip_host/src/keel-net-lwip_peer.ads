--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.LWIP_Peer (test only): a second, symbol-renamed copy of
--  Keel.Net.LWIP, a Keel.Net backend on lwIP 2.2.1 in
--  NO_SYS mode with the raw API and static pools (no C heap), over
--  any Keel.Net.Link Ethernet link (docs/design/iot-networking.md,
--  sections 3 and 6.1). MCU-agnostic: no RP2350, CYW43 or Pico code;
--  the link driver (CYW43, ESP32-P4 EMAC, ESP32-S3 Wi-Fi, a host
--  virtual wire) is supplied by its discriminant.
--
--  Eight socket slots, caller-owned socket buffers, static IPv4 or
--  DHCP. lwIP keeps one stack per program, so one LWIP_Handle may be
--  open at a time (a second Open returns In_Use).
with Keel.Time;
with Keel.Net.Backend; use Keel.Net.Backend;
with Keel.Net.Link;
with Interfaces;

package Keel.Net.LWIP_Peer is

   type LWIP_Handle
     (Link : not null access Keel.Net.Link.Link_Handle'Class)
   is new Backend_Handle with private;

   --  Static: set the address, netmask and gateway. DHCP: start the
   --  DHCP client; Link_State_Of becomes Address_Ready once bound.
   --  In_Use: already open, or another LWIP_Handle is open.
   --  Invalid_Config: no MAC address on the link, or static without
   --  an address or netmask.
   overriding procedure Open
     (N : in out LWIP_Handle; Config : Settings; Stat : out Net_Status);
   --  Abort every socket and stop the stack
   overriding procedure Close (N : in out LWIP_Handle; Stat : out Net_Status);
   --  Link state, received frames into lwIP, lwIP timers, sockets
   overriding procedure Poll
     (N : in out LWIP_Handle; Now : Keel.Time.Time; Stat : out Net_Status);

   --  lwIP assertions since start-up (0 in normal operation)
   function Assert_Count return Interfaces.Unsigned_32;
   --  Reseed lwIP's pseudo-random source (ISNs, DHCP XIDs) from the
   --  board's random source; call before Open.
   procedure Seed (Value : Interfaces.Unsigned_32);

   overriding procedure Acquire_Slot
     (B : in out LWIP_Handle; Kind : Transport;
      Slot : out Socket_Slot; Stat : out Net_Status);
   overriding procedure Release_Slot
     (B : in out LWIP_Handle; Slot : Valid_Slot; Stat : out Net_Status);
   overriding procedure Start_Connect
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      To : IPv4_Address; Port : Port_Number; Stat : out Net_Status);
   overriding procedure Start_Listen
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status);
   overriding procedure Bind_UDP
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status);
   overriding procedure Start_Close
     (B : in out LWIP_Handle; Slot : Valid_Slot; Stat : out Net_Status);
   overriding procedure Slot_State
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      State : out Socket_State; Reason : out Net_Status);
   overriding procedure Pull
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural; Stat : out Net_Status);
   overriding procedure Push
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      From : Byte_Array; Sent : out Natural; Stat : out Net_Status);
   overriding procedure Pending_Datagram
     (B : in out LWIP_Handle; Slot : Valid_Slot; Size : out Natural);
   overriding procedure Pull_Datagram
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural;
      From : out IPv4_Address; Port : out Port_Number;
      Stat : out Net_Status);
   overriding procedure Push_Datagram
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      Data : Byte_Array; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status);

private
   type LWIP_Handle
     (Link : not null access Keel.Net.Link.Link_Handle'Class)
   is new Backend_Handle with record
      DHCP : Boolean := False;
   end record;
end Keel.Net.LWIP_Peer;
