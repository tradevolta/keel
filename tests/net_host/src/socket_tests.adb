--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net, Keel.Net.Sockets and Keel.Net.TCP_Streams on the fake
with Keel.Device;
with Keel.Net;             use Keel.Net;
with Keel.Net.Backend;     use Keel.Net.Backend;
with Keel.Net.Sockets;     use Keel.Net.Sockets;
with Keel.Net.TCP_Streams; use Keel.Net.TCP_Streams;
with Keel.Net.Rings;
with Keel.Net.Fake;        use Keel.Net.Fake;
with Checks;               use Checks;
with Interfaces;           use type Interfaces.Unsigned_8;

package body Socket_Tests is

   --  Caller-owned buffers, at library level (decision 3)
   Rx1 : aliased Byte_Array := [0 .. 63 => 0];
   Tx1 : aliased Byte_Array := [0 .. 63 => 0];
   Rx2 : aliased Byte_Array := [0 .. 63 => 0];
   Tx2 : aliased Byte_Array := [0 .. 63 => 0];
   URx : aliased Byte_Array := [0 .. 99 => 0];
   UTx : aliased Byte_Array := [0 .. 99 => 0];
   Tiny : aliased Byte_Array := [0 .. 7 => 0];
   Empty : aliased Byte_Array := [1 .. 0 => 0];

   Server : constant IPv4_Address := [192, 168, 1, 10];
   Me : constant Settings :=
     (Mode => Static, Address => [192, 168, 1, 20],
      Netmask => [255, 255, 255, 0], Gateway => [192, 168, 1, 1],
      DNS => [192, 168, 1, 1]);

   function Bytes (S : String) return Byte_Array is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for I in S'Range loop
         R (I - S'First) := Character'Pos (S (I));
      end loop;
      return R;
   end Bytes;

   procedure Status_Mapping is
   begin
      Check ("Net_Status starts with Keel.Device.Status, in order",
             (for all S in Keel.Device.Status =>
                Net_Status'Pos (To_Net_Status (S))
                  = Keel.Device.Status'Pos (S)
                and then To_Net_Status (S)'Image = S'Image));
   end Status_Mapping;

   procedure Rings_Test is
      use Keel.Net.Rings;
      R : Ring;
      Buf : Byte_Array (10 .. 14) := [others => 0];
      Out3 : Byte_Array (0 .. 2);
      Taken, Got : Natural;
   begin
      Put (R, Buf, [1, 2, 3, 4], Taken);
      Check ("ring: put 4 into 5", Taken = 4 and then R.Count = 4);
      Get (R, Buf, Out3, Got);
      Check ("ring: get 3 oldest", Got = 3 and then Out3 = [1, 2, 3]);
      Put (R, Buf, [5, 6, 7, 8, 9], Taken);
      Check ("ring: wraps, takes what fits", Taken = 4 and then R.Count = 5);
      Get (R, Buf, Out3, Got);
      Check ("ring: order kept across the wrap",
             Got = 3 and then Out3 = [4, 5, 6]);
      Get (R, Buf, Out3, Got);
      Check ("ring: the last two", Got = 2 and then Out3 (0 .. 1) = [7, 8]);
   end Rings_Test;

   procedure Handle_Test is
      N : Network;
      St : Net_Status;
   begin
      Check ("net: not open at first", not Is_Open (N));
      Poll (N, 0, St);
      Check ("net: Poll before Open is Not_Open", St = Not_Open);
      Open (N, (Mode => Static, others => <>), St);
      Check ("net: static with no address is Invalid_Config",
             St = Invalid_Config);
      Open (N, Me, St);
      Check ("net: open, static", St = Ok and then Is_Open (N)
             and then Link_State_Of (N) = Address_Ready
             and then Address_Of (N) = Me.Address
             and then Settings_Of (N) = Me);
      Open (N, Me, St);
      Check ("net: second Open is In_Use", St = In_Use);
      Close (N, St);
      Check ("net: closed", St = Ok and then not Is_Open (N)
             and then Link_State_Of (N) = Link_Down);
      Open (N, (Mode => DHCP, others => <>), St);
      Check ("net: DHCP open waits for a lease",
             St = Ok and then Link_State_Of (N) = Link_Up);
      Poll (N, 0, St);
      Check ("net: lease after a Poll",
             Link_State_Of (N) = Address_Ready
             and then Address_Of (N) = Fake_Lease);
   end Handle_Test;

   procedure TCP_Test is
      N : Network;
      S, T : TCP_Socket;
      St : Net_Status;
      Got, Sent : Natural;
      Buf : Byte_Array (0 .. 99);
      Peer : Byte_Array (0 .. 99);
   begin
      Open_TCP (N, S, Rx1'Access, Tx1'Access, St);
      Check ("tcp: Open_TCP on a closed net is Not_Open", St = Not_Open);
      Open (N, Me, St);
      Open_TCP (N, S, Empty'Access, Tx1'Access, St);
      Check ("tcp: empty buffer is Invalid_Config", St = Invalid_Config);
      Open_TCP (N, S, null, Tx1'Access, St);
      Check ("tcp: missing buffer is Invalid_Config", St = Invalid_Config);
      Open_TCP (N, S, Rx1'Access, Tx1'Access, St);
      Check ("tcp: open", St = Ok and then Slot_Of (S) /= No_Slot
             and then State_Of (N, S) = Opening);
      Send (N, S, Bytes ("x"), Sent, St);
      Check ("tcp: send before connect is Not_Connected",
             St = Not_Connected and then Sent = 0);
      Connect (N, S, Server, 0, St);
      Check ("tcp: port 0 is Invalid_Config", St = Invalid_Config);
      Connect (N, S, Server, 1883, St);
      Check ("tcp: connect started", St = Ok
             and then State_Of (N, S) = Connecting);
      Receive (N, S, Buf, Got, St);
      Check ("tcp: receive while connecting is Would_Block",
             St = Would_Block and then Got = 0);
      Poll (N, 0, St);
      Check ("tcp: connected after a Poll",
             State_Of (N, S) = Connected
             and then Remote_Of (N, Slot_Of (S)) = Server
             and then Remote_Port_Of (N, Slot_Of (S)) = 1883);
      Send (N, S, Bytes ("hello"), Sent, St);
      Check ("tcp: send queues", St = Ok and then Sent = 5
             and then Space_Of (N, S) = 64 - 5);
      Check ("tcp: nothing leaves before Poll",
             Peer_Pending (N, Slot_Of (S)) = 0);
      Poll (N, 0, St);
      Peer_Take (N, Slot_Of (S), Peer, Got);
      Check ("tcp: the peer gets it after Poll",
             Got = 5 and then Peer (0 .. 4) = Bytes ("hello")
             and then Space_Of (N, S) = 64);
      --  Caller's buffer is the limit: 64 of 100
      Send (N, S, [0 .. 99 => 7], Sent, St);
      Check ("tcp: send takes what fits", St = Ok and then Sent = 64);
      Send (N, S, [1, 2], Sent, St);
      Check ("tcp: full send buffer is Would_Block",
             St = Would_Block and then Sent = 0);
      Set_Chunk (N, 10);
      Poll (N, 0, St);
      Check ("tcp: partial push leaves the rest queued",
             Peer_Pending (N, Slot_Of (S)) > 0
             and then Space_Of (N, S) < 64);
      Set_Chunk (N, 4096);
      Poll (N, 0, St);
      Peer_Take (N, Slot_Of (S), Peer, Got);
      Check ("tcp: all 64 arrive in order",
             Got = 64 and then (for all I in 0 .. 63 => Peer (I) = 7));
      --  Receive side, buffer limit and order
      Peer_Send (N, Slot_Of (S), [0 .. 79 => 3]);
      Poll (N, 0, St);
      Check ("tcp: receive buffer fills to its size",
             Available_Of (N, S) = 64);
      Receive (N, S, Buf (0 .. 49), Got, St);
      Check ("tcp: read 50", St = Ok and then Got = 50);
      Poll (N, 0, St);
      Receive (N, S, Buf, Got, St);
      Check ("tcp: the remaining 30 after Poll", St = Ok and then Got = 30
             and then (for all I in 0 .. 29 => Buf (I) = 3));
      Receive (N, S, Buf, Got, St);
      Check ("tcp: drained is Would_Block", St = Would_Block);
      --  Orderly close by the peer: data first, then Connection_Closed
      Peer_Send (N, Slot_Of (S), Bytes ("bye"));
      Peer_Close (N, Slot_Of (S));
      Poll (N, 0, St);
      Receive (N, S, Buf, Got, St);
      Check ("tcp: last bytes before the close",
             St = Ok and then Got = 3 and then Buf (0 .. 2) = Bytes ("bye"));
      Receive (N, S, Buf, Got, St);
      Check ("tcp: then Connection_Closed", St = Connection_Closed);
      Close (N, S, St);
      Check ("tcp: close", St = Ok and then Slot_Of (S) = No_Slot);
      Receive (N, S, Buf, Got, St);
      Check ("tcp: use after close is Not_Open", St = Not_Open);
      --  Refused
      Open_TCP (N, T, Rx2'Access, Tx2'Access, St);
      Refuse_Next_Connect (N);
      Connect (N, T, Server, 80, St);
      Poll (N, 0, St);
      Receive (N, T, Buf, Got, St);
      Check ("tcp: refused", State_Of (N, T) = Failed
             and then St = Connection_Refused);
      Close (N, T, St);
      --  Reset
      Open_TCP (N, T, Rx2'Access, Tx2'Access, St);
      Connect (N, T, Server, 80, St);
      Poll (N, 0, St);
      Peer_Reset (N, Slot_Of (T));
      Poll (N, 0, St);
      Send (N, T, [1], Sent, St);
      Check ("tcp: reset", St = Connection_Reset);
      Close (N, T, St);
      --  Listen
      Open_TCP (N, T, Rx2'Access, Tx2'Access, St);
      Listen (N, T, 8080, St);
      Check ("tcp: listening", St = Ok and then State_Of (N, T) = Listening
             and then Local_Port_Of (N, Slot_Of (T)) = 8080);
      Poll (N, 0, St);
      Peer_Connect (N, Slot_Of (T));
      Poll (N, 0, St);
      Check ("tcp: a peer connects", State_Of (N, T) = Connected);
      Close (N, T, St);
   end TCP_Test;

   procedure Slots_Test is
      N : Network;
      A, B, C : TCP_Socket;
      St : Net_Status;
   begin
      Open (N, Me, St);
      Set_Slots (N, 2);
      Open_TCP (N, A, Rx1'Access, Tx1'Access, St);
      Open_TCP (N, B, Rx2'Access, Tx2'Access, St);
      Open_TCP (N, C, URx'Access, UTx'Access, St);
      Check ("slots: none left is No_Resources",
             St = No_Resources and then Slot_Of (C) = No_Slot);
      Close (N, A, St);
      Open_TCP (N, C, Rx1'Access, Tx1'Access, St);
      Check ("slots: a closed slot is reused", St = Ok);
      Close (N, B, St);
      Close (N, C, St);
      Close (N, C, St);
      Check ("slots: closing twice is Not_Open", St = Not_Open);
   end Slots_Test;

   procedure UDP_Test is
      N : Network;
      U : UDP_Socket;
      St : Net_Status;
      Got : Natural;
      Buf : Byte_Array (0 .. 99);
      From : IPv4_Address;
      Port : Port_Number;
   begin
      Open (N, Me, St);
      Open_UDP (N, U, 5000, Tiny'Access, UTx'Access, St);
      Check ("udp: a buffer no larger than the header is Invalid_Config",
             St = Invalid_Config);
      Open_UDP (N, U, 5000, URx'Access, UTx'Access, St);
      Check ("udp: open and bound", St = Ok
             and then Local_Port_Of (N, Slot_Of (U)) = 5000);
      Send_To (N, U, Bytes ("ping"), Server, 53, St);
      Check ("udp: queued", St = Ok);
      Send_To (N, U, [0 .. 95 => 1], Server, 53, St);
      Check ("udp: larger than the send buffer is Protocol_Error",
             St = Protocol_Error);
      Poll (N, 0, St);
      Peer_Take_Datagram (N, Slot_Of (U), Buf, Got, From, Port);
      Check ("udp: the peer gets one datagram",
             Got = 4 and then Buf (0 .. 3) = Bytes ("ping")
             and then From = Server and then Port = 53);
      Peer_Send_Datagram (N, Slot_Of (U), Bytes ("one"), Server, 53);
      Peer_Send_Datagram (N, Slot_Of (U), Bytes ("two!"), Server, 54);
      Poll (N, 0, St);
      Receive_From (N, U, Buf, Got, From, Port, St);
      Check ("udp: first datagram, whole",
             St = Ok and then Got = 3 and then Buf (0 .. 2) = Bytes ("one")
             and then Port = 53);
      Receive_From (N, U, Buf (0 .. 1), Got, From, Port, St);
      Check ("udp: second, cut to the caller's array",
             St = Ok and then Got = 2 and then Buf (0 .. 1) = Bytes ("tw")
             and then Port = 54);
      Receive_From (N, U, Buf, Got, From, Port, St);
      Check ("udp: none left is Would_Block", St = Would_Block);
      Peer_Send_Datagram (N, Slot_Of (U), [0 .. 199 => 9], Server, 53);
      Peer_Send_Datagram (N, Slot_Of (U), Bytes ("ok"), Server, 53);
      Poll (N, 0, St);
      Receive_From (N, U, Buf, Got, From, Port, St);
      Check ("udp: a datagram that can never fit is dropped",
             St = Ok and then Got = 2 and then Buf (0 .. 1) = Bytes ("ok"));
      Close (N, U, St);
      Check ("udp: closed", St = Ok);
   end UDP_Test;

   Net : aliased Network;

   procedure Stream_Test is
      S : TCP_Stream (Net'Access);
      St : Net_Status;
      Got, Sent : Natural;
      Buf : Byte_Array (0 .. 9);
   begin
      Open (Net, Me, St);
      Open (S, Rx1'Access, Tx1'Access, St);
      Connect (S, Server, 1883, St);
      Check ("stream: not open while connecting", not Is_Open (S));
      Poll (Net, 0, St);
      Check ("stream: open when connected", Is_Open (S));
      Write (S, Bytes ("abc"), Sent, St);
      Poll (Net, 0, St);
      Peer_Take (Net, Slot_Of (S), Buf, Got);
      Check ("stream: write reaches the peer",
             Sent = 3 and then Got = 3 and then Buf (0 .. 2) = Bytes ("abc"));
      Peer_Send (Net, Slot_Of (S), Bytes ("xyz"));
      Poll (Net, 0, St);
      Check ("stream: Available_Of", Available_Of (S) = 3);
      Read (S, Buf, Got, St);
      Check ("stream: read", St = Ok and then Got = 3
             and then Buf (0 .. 2) = Bytes ("xyz"));
      Read (S, Buf, Got, St);
      Check ("stream: empty read is Would_Block, Got 0",
             St = Would_Block and then Got = 0);
      Close (S, St);
      Close (Net, St);
   end Stream_Test;

   procedure Run is
   begin
      Status_Mapping;
      Rings_Test;
      Handle_Test;
      TCP_Test;
      Slots_Test;
      UDP_Test;
      Stream_Test;
   end Run;
end Socket_Tests;
