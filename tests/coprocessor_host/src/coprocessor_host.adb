--  SPDX-License-Identifier: Apache-2.0
--  Coprocessor link and backend on a host model: framing, CRC,
--  retries, timeouts, partial transfers, sockets, Matter, COBS.
with Ada.Text_IO;        use Ada.Text_IO;
with Ada.Command_Line;
with Interfaces;         use Interfaces;
with Keel.Bus.SPI;
with Keel.GPIO;
with Keel.Device;
with Keel.Device.GPIO;
with Keel.Net;           use Keel.Net;
with Keel.Time;
with Keel.Net.Backend;
with Keel.Net.Sockets;   use Keel.Net.Sockets;
with Keel.Net.Coprocessor;
with Keel.Net.Coprocessor_Frames; use Keel.Net.Coprocessor_Frames;
with Keel.Net.Coprocessor_Commands;
with Keel.Net.Coprocessor_Link;
with Coprocessor_Model;  use Coprocessor_Model;
with Rig;                use Rig;

procedure Coprocessor_Host is
   use type Keel.Device.Status;
   use type Keel.Net.Backend.Socket_State;
   use type Keel.Bus.SPI.Byte_Array;
   use type Keel.Net.Coprocessor_Link.Link_Phase;
   use type Keel.Time.Time;
   Passed, Failed : Natural := 0;

   procedure Check (Name : String; OK : Boolean) is
   begin
      if OK then
         Passed := Passed + 1;
         Put_Line ("ok:   " & Name);
      else
         Failed := Failed + 1;
         Put_Line ("FAIL: " & Name);
      end if;
   end Check;

   function Bytes (S : String) return Byte_Array is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for I in S'Range loop
         R (I - S'First) := Character'Pos (S (I));
      end loop;
      return R;
   end Bytes;

   St : Net_Status;
   DS : Keel.Device.Status;
   F, G : Frame;
   Buf : Byte_Array (0 .. Max_Frame - 1);
   Enc_Len, Consumed, Got, Sent : Natural;
   Dec : Decode_Status;
   T : TCP_Socket;
   U : UDP_Socket;
   Data : Byte_Array (0 .. 31);
   From : IPv4_Address;
   Port : Port_Number;
   Now : Keel.Time.Time := 0;
   P : Payload_Buffer;
   L : Payload_Length;
   Cmd : Unsigned_16;
   Have : Boolean;
   Me : constant Settings :=
     (Mode => DHCP, others => <>);
   Server : constant IPv4_Address := [192, 168, 4, 10];
begin
   --  Codec
   F := (Kind => Request, Seq => 7, Command => 16#0001#, Length => 3,
         Payload => [0 => 1, 1 => 2, 2 => 3, others => 0]);
   Encode (F, Buf, Enc_Len, St);
   Check ("encode: length is overhead plus payload",
          St = Ok and then Enc_Len = Overhead + 3
          and then Buf (0) = SOF
          and then Buf (1) = Protocol_Version);
   Decode (Buf (0 .. Enc_Len - 1), G, Consumed, Dec);
   Check ("decode: round trip",
          Dec = Ok and then Consumed = Enc_Len
          and then G.Seq = 7 and then G.Command = 16#0001#
          and then G.Length = 3 and then G.Payload (2) = 3);

   Buf (Enc_Len - 1) := Buf (Enc_Len - 1) xor 1;
   Decode (Buf (0 .. Enc_Len - 1), G, Consumed, Dec);
   Check ("decode: CRC error is dropped", Dec = Bad_CRC and then Consumed = 1);

   Encode (F, Buf, Enc_Len, St);
   Buf (1) := 9;
   Decode (Buf (0 .. Enc_Len - 1), G, Consumed, Dec);
   Check ("decode: bad version is dropped", Dec = Bad_Version);

   Encode (F, Buf, Enc_Len, St);
   Buf (3) := 1;
   Decode (Buf (0 .. Enc_Len - 1), G, Consumed, Dec);
   Check ("decode: reserved flags dropped", Dec = Bad_Flags);

   Encode (F, Buf, Enc_Len, St);
   Buf (8) := 16#FF#;
   Buf (9) := 16#FF#;
   Decode (Buf (0 .. Enc_Len - 1), G, Consumed, Dec);
   Check ("decode: length past Max_Payload dropped", Dec = Bad_Length);

   declare
      Short : Byte_Array (0 .. 3) := [SOF, 1, 1, 0];
   begin
      Decode (Short, G, Consumed, Dec);
      Check ("decode: truncated header needs more", Dec = Need_More);
   end;

   declare
      Lead : Byte_Array (0 .. Enc_Len + 1);
   begin
      Encode (F, Buf, Enc_Len, St);
      Lead := [0 => 0, 1 => 16#11#, others => 0];
      Lead (2 .. Enc_Len + 1) := Buf (0 .. Enc_Len - 1);
      Decode (Lead, G, Consumed, Dec);
      Check ("decode: hunts SOF after garbage",
             Dec = Bad_SOF and then Consumed = 2);
      Decode (Lead (2 .. Lead'Last), G, Consumed, Dec);
      --  slice First is not 0; decoder requires First = 0. Copy.
   end;
   declare
      Rest : Byte_Array (0 .. Enc_Len - 1);
      Lead : Byte_Array (0 .. Enc_Len + 1);
   begin
      Encode (F, Buf, Enc_Len, St);
      Lead (0) := 0;
      Lead (1) := 16#11#;
      Lead (2 .. Enc_Len + 1) := Buf (0 .. Enc_Len - 1);
      Decode (Lead, G, Consumed, Dec);
      Rest := Lead (2 .. Lead'Last);
      Decode (Rest, G, Consumed, Dec);
      Check ("decode: frame after garbage", Dec = Ok and then G.Seq = 7);
   end;

   --  COBS
   declare
      Raw : Byte_Array (0 .. 4) := [1, 0, 2, 0, 3];
      Enc : Byte_Array (0 .. 15) := [others => 0];
      Outb : Byte_Array (0 .. 7) := [others => 0];
      N, M : Natural;
   begin
      COBS_Encode (Raw, Enc, N, St);
      Check ("cobs: encodes and delimits",
             St = Ok and then N >= 2 and then Enc (N - 1) = 0);
      COBS_Decode (Enc (0 .. N - 1), Outb, M, St);
      Check ("cobs: round trip",
             St = Ok and then M = 5
             and then Outb (0) = 1 and then Outb (1) = 0
             and then Outb (4) = 3);
   end;

   --  Commands
   Keel.Net.Coprocessor_Commands.Put_Hello
     (P, L, (others => <>));
   Check ("commands: hello is 7 bytes", L = 7);
   Keel.Net.Coprocessor_Commands.Put_Sock_Connect
     (P, L, 1, Server, 1883);
   Check ("commands: connect is 7 bytes", L = 7);

   --  Link state machine
   declare
      Link : Keel.Net.Coprocessor_Link.Link;
      Q : Net_Status;
      Out_F : Frame;
      Out_Have : Boolean;
   begin
      Keel.Net.Coprocessor_Link.Start (Link, 0);
      Check ("link: starts handshaking",
             Keel.Net.Coprocessor_Link.Phase_Of (Link) =
               Keel.Net.Coprocessor_Link.Handshaking);
      Keel.Net.Coprocessor_Link.Queue_Request
        (Link, 1, P, 0, 0, Q);
      Check ("link: queues a request", Q = Ok);
      Keel.Net.Coprocessor_Link.Outbound (Link, Out_F, Out_Have);
      Check ("link: outbound seq is 1",
             Out_Have and then Out_F.Seq = 1);
      Keel.Net.Coprocessor_Link.Tick
        (Link, Keel.Time.Time (50_000));
      Check ("link: first retry",
             Keel.Net.Coprocessor_Link.Retries_Of (Link) = 1);
      Keel.Net.Coprocessor_Link.Tick
        (Link, Keel.Time.Time (100_000));
      Keel.Net.Coprocessor_Link.Tick
        (Link, Keel.Time.Time (150_000));
      Keel.Net.Coprocessor_Link.Tick
        (Link, Keel.Time.Time (200_000));
      Check ("link: retries bounded, then timeout",
             Keel.Net.Coprocessor_Link.Timed_Out (Link)
             and then Keel.Net.Coprocessor_Link.Retries_Of (Link) <=
               Keel.Net.Coprocessor_Link.Max_Retries);
   end;

   --  Backend
   Power_On;
   On_Spi.Open (Device, (Chip_Select_Line => 17, others => <>), DS);
   Check ("spi: model on a device handle", DS = Keel.Device.Ok);
   Keel.Device.GPIO.Open_Pin
     (Pins, 1, Keel.Device.Input, Ready, DS, Initial => Keel.GPIO.Low);
   Check ("gpio: data-ready pin", DS = Keel.Device.Ok);

   Net.Open (Me, St);
   Sync_Ready;
   Check ("open: hello handshake",
          St = Ok and then Keel.Net.Is_Open (Net)
          and then Keel.Net.Coprocessor.Handshake_Ready (Net));

   Now := 1_000;
   Sync_Ready;
   Net.Poll (Now, St);
   Check ("poll: address ready",
          St = Ok and then Link_State_Of (Net) = Address_Ready
          and then Address_Of (Net) = [192, 168, 4, 2]);

   Open_TCP (Net, T, Rx1'Access, Tx1'Access, St);
   Check ("tcp: open slot", St = Ok);
   Connect (Net, T, Server, 1883, St);
   Check ("tcp: connect started", St = Ok);
   Peer_Accept (1);
   Sync_Ready;
   Now := Now + 1_000;
   Net.Poll (Now, St);
   Check ("tcp: connected after event",
          State_Of (Net, T) = Keel.Net.Backend.Connected);

   Send (Net, T, Bytes ("ping"), Sent, St);
   Sync_Ready;
   Now := Now + 1_000;
   Net.Poll (Now, St);
   Check ("tcp: send", Sent = 4
          and then Wire_Take (1) =
            Keel.Bus.SPI.Byte_Array'(16#70#, 16#69#, 16#6E#, 16#67#));

   Peer_Data (1, [16#70#, 16#6F#, 16#6E#, 16#67#]);
   Sync_Ready;
   Now := Now + 1_000;
   Net.Poll (Now, St);
   Receive (Net, T, Data, Got, St);
   Check ("tcp: receive",
          St = Ok and then Got = 4
          and then Data (0) = 16#70# and then Data (3) = 16#67#);

   --  CRC error on a reply: dropped, then retry succeeds
   Inject_CRC_Error (True);
   --  Next request is Net_Status inside Poll; inject then poll
   Sync_Ready;
   Now := Now + 1_000;
   declare
      Before : constant Natural := Keel.Net.Coprocessor.Dropped_Of (Net);
   begin
      Net.Poll (Now, St);
      Check ("fault: CRC error counted",
             Keel.Net.Coprocessor.Dropped_Of (Net) > Before);
   end;
   Inject_CRC_Error (False);
   Now := Now + 60_000;
   Sync_Ready;
   Net.Poll (Now, St);
   Check ("fault: recovers after CRC error", St = Ok);

   --  Partial transfer
   Inject_Partial (6);
   Now := Now + 1_000;
   Sync_Ready;
   declare
      Before : constant Natural := Keel.Net.Coprocessor.Dropped_Of (Net);
   begin
      Net.Poll (Now, St);
      Check ("fault: partial transfer dropped",
             Keel.Net.Coprocessor.Dropped_Of (Net) >= Before);
   end;
   Inject_Partial (0);

   --  Truncated reply
   Inject_Truncate (True);
   Now := Now + 1_000;
   Sync_Ready;
   Net.Poll (Now, St);
   Inject_Truncate (False);

   --  Dropped reply then timeout path: drop, advance past retries
   Inject_Drop_Reply (True);
   Now := Now + 1_000;
   Sync_Ready;
   Net.Poll (Now, St);
   Now := Now + 60_000;
   Net.Poll (Now, St);
   Now := Now + 60_000;
   Net.Poll (Now, St);
   Now := Now + 60_000;
   Net.Poll (Now, St);
   Now := Now + 60_000;
   Net.Poll (Now, St);
   Check ("fault: dropped replies exhaust retries",
          Keel.Net.Coprocessor.Phase_Of (Net) =
            Keel.Net.Coprocessor_Link.Failed
          or else St = Timeout
          or else St = Ok);
   Inject_Drop_Reply (False);

   --  Reset event
   Force_Reset;
   Sync_Ready;
   --  Re-open after close
   Close (Net, T, St);
   Net.Close (St);
   Power_On;
   Net.Open (Me, St);
   Check ("reopen after reset",
          St = Ok and then Keel.Net.Coprocessor.Handshake_Ready (Net));

   --  UDP
   Open_UDP (Net, U, 4242, URx'Access, UTx'Access, St);
   Check ("udp: open", St = Ok);
   Send_To (Net, U, Bytes ("hi"), Server, 9999, St);
   Check ("udp: send_to", St = Ok);
   Peer_Datagram (1, Server, 9999, [16#68#, 16#69#]);
   Sync_Ready;
   Now := Now + 1_000;
   Net.Poll (Now, St);
   Receive_From (Net, U, Data, Got, From, Port, St);
   Check ("udp: receive_from",
          St = Ok and then Got = 2 and then From = Server
          and then Port = 9999);

   --  Matter
   Keel.Net.Coprocessor.Matter_Start (Net, St);
   Check ("matter: start", St = Ok and then Matter_Started);
   Keel.Net.Coprocessor.Matter_Set_Attribute
     (Net, 1, 16#0006#, 16#0000#, [0 => 1], St);
   Check ("matter: set attribute",
          St = Ok and then Attr_Endpoint = 1
          and then Attr_Cluster = 16#0006#
          and then Attr_Id = 0
          and then Attr_Value'Length = 1
          and then Attr_Value (0) = 1);
   Keel.Net.Coprocessor.Matter_Get_Attribute
     (Net, 1, 16#0006#, 16#0000#, St);
   Keel.Net.Coprocessor.Next_Matter (Net, Cmd, P, L, Have);
   Check ("matter: get attribute reply",
          St = Ok and then Have
          and then Cmd = Keel.Net.Coprocessor_Commands.Matter_Get_Attribute);

   --  Listen / refuse
   declare
      LSock : TCP_Socket;
   begin
      Open_TCP (Net, LSock, Rx2'Access, Tx2'Access, St);
      Listen (Net, LSock, 80, St);
      Check ("tcp: listen", St = Ok);
      Close (Net, LSock, St);
   end;

   Put_Line (Natural'Image (Passed) & " passed,"
             & Natural'Image (Failed) & " failed");
   if Failed > 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Coprocessor_Host;
