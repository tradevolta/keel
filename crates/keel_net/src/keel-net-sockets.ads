--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.Sockets (experimental): TCP and UDP sockets opened on a
--  backend (section 4.2 of docs/design/iot-networking.md). A socket
--  is a slot number; every call takes the network handle as well, so
--  a socket holds no access value to it. The receive and send buffers
--  are the caller's (decision 3), declared at library level, and the
--  socket uses them from Open until Close. Nothing blocks: Poll the
--  network handle between calls.
with Keel.Net.Backend; use Keel.Net.Backend;

package Keel.Net.Sockets is

   subtype Socket_State is Keel.Net.Backend.Socket_State;

   type TCP_Socket is limited private;
   type UDP_Socket is limited private;

   --  No_Resources: every slot is taken. Invalid_Config: an empty or
   --  missing buffer. Not_Open: the network handle is not open.
   procedure Open_TCP
     (N : in out Backend_Handle'Class; S : out TCP_Socket;
      Rx, Tx : Buffer_Access; Stat : out Net_Status);

   --  Ok once started: State_Of is Connecting until a Poll sees the
   --  result, then Connected or Failed (Receive then says why)
   procedure Connect
     (N : in out Backend_Handle'Class; S : in out TCP_Socket;
      To : IPv4_Address; Port : Port_Number; Stat : out Net_Status);

   --  Wait for one peer on Port; the socket becomes Connected
   procedure Listen
     (N : in out Backend_Handle'Class; S : in out TCP_Socket;
      Port : Port_Number; Stat : out Net_Status);

   --  Copy up to Data'Length received bytes; Got bytes were written
   --  from Data'First. Would_Block: none yet, still connected.
   --  Connection_Closed: the peer closed and every byte was read.
   procedure Receive
     (N : in out Backend_Handle'Class; S : in out TCP_Socket;
      Data : out Byte_Array; Got : out Natural; Stat : out Net_Status)
     with Post => Got <= Data'Length;

   --  Queue as much of Data as fits; Sent may be less than its length
   procedure Send
     (N : in out Backend_Handle'Class; S : in out TCP_Socket;
      Data : Byte_Array; Sent : out Natural; Stat : out Net_Status)
     with Post => Sent <= Data'Length;

   procedure Close
     (N : in out Backend_Handle'Class; S : in out TCP_Socket;
      Stat : out Net_Status);

   function State_Of
     (N : Backend_Handle'Class; S : TCP_Socket) return Socket_State;
   --  Bytes received and not yet read
   function Available_Of
     (N : Backend_Handle'Class; S : TCP_Socket) return Natural;
   --  Bytes Send can still queue
   function Space_Of
     (N : Backend_Handle'Class; S : TCP_Socket) return Natural;
   function Slot_Of (S : TCP_Socket) return Socket_Slot;

   --  A UDP socket on Local_Port. Each buffer holds whole datagrams,
   --  each behind an 8-byte header.
   procedure Open_UDP
     (N : in out Backend_Handle'Class; S : out UDP_Socket;
      Local_Port : Port_Number; Rx, Tx : Buffer_Access;
      Stat : out Net_Status);

   --  One datagram per call. Would_Block: the send buffer has no room
   --  for it yet. Protocol_Error: it can never fit the send buffer.
   procedure Send_To
     (N : in out Backend_Handle'Class; S : in out UDP_Socket;
      Data : Byte_Array; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status);

   --  The oldest datagram received; one larger than Data is cut to
   --  Data'Length and the rest dropped
   procedure Receive_From
     (N : in out Backend_Handle'Class; S : in out UDP_Socket;
      Data : out Byte_Array; Got : out Natural;
      From : out IPv4_Address; Port : out Port_Number;
      Stat : out Net_Status)
     with Post => Got <= Data'Length;

   procedure Close
     (N : in out Backend_Handle'Class; S : in out UDP_Socket;
      Stat : out Net_Status);

   function Slot_Of (S : UDP_Socket) return Socket_Slot;

private
   type TCP_Socket is limited record
      Slot : Socket_Slot := No_Slot;
   end record;

   type UDP_Socket is limited record
      Slot : Socket_Slot := No_Slot;
   end record;

   function Slot_Of (S : TCP_Socket) return Socket_Slot is (S.Slot);
   function Slot_Of (S : UDP_Socket) return Socket_Slot is (S.Slot);
end Keel.Net.Sockets;
