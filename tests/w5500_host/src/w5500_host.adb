--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.W5500 on a register model of the chip: Open and its
--  checks, the registers it writes, the link, TCP connect, send and
--  receive across the 16-bit pointer wrap, refusal, timeout, reset,
--  orderly close, UDP, and running out of sockets.
with Ada.Text_IO;            use Ada.Text_IO;
with Ada.Command_Line;
with Interfaces;             use Interfaces;
with Keel.Device;
with Keel.Bus.SPI;
with Keel.Net;               use Keel.Net;
with Keel.Net.Backend;
with Keel.Net.Sockets;       use Keel.Net.Sockets;
with Keel.Net.W5500;         use Keel.Net.W5500;
with Keel.Net.W5500_Frames;  use Keel.Net.W5500_Frames;
with W5500_Model;            use W5500_Model;
with Rig;                    use Rig;

procedure W5500_Host is
   use type Keel.Device.Status;
   use type Keel.Bus.SPI.Byte_Array;
   use type Keel.Net.Backend.Socket_State;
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
   function Spi (B : Byte_Array) return Keel.Bus.SPI.Byte_Array is
     (Keel.Bus.SPI.Byte_Array (B));

   function Commons (First, Last : Natural) return Keel.Bus.SPI.Byte_Array is
     ([for A in First .. Last => Common_Of (A)]);
   function Regs (S : Socket; First, Last : Natural)
     return Keel.Bus.SPI.Byte_Array is
     ([for A in First .. Last => Register_Of (S, A)]);
   subtype SB is Keel.Bus.SPI.Byte_Array;

   Server : constant IPv4_Address := [192, 168, 1, 10];
   Me : constant Settings :=
     (Mode => Static, Address => [192, 168, 1, 20],
      Netmask => [255, 255, 255, 0], Gateway => [192, 168, 1, 1],
      DNS => [192, 168, 1, 1]);
   MAC : constant MAC_Address := [16#02#, 16#4B#, 16#45#, 16#45#, 16#4C#, 1];

   St : Net_Status;
   DS : Keel.Device.Status;
   T, T2 : TCP_Socket;
   U : UDP_Socket;
   Buf : Byte_Array (0 .. 99);
   Got, Sent : Natural;
   From : IPv4_Address;
   Port : Port_Number;
begin
   Check ("frames: control bytes (datasheet Table 3)",
          Control (Common, 0, False) = 16#00#
          and then Control (Common, 0, True) = 16#04#
          and then Control (Socket_Registers, 0, False) = 16#08#
          and then Control (Socket_Tx_Buffer, 0, True) = 16#14#
          and then Control (Socket_Rx_Buffer, 7, False) = 16#F8#);
   Check ("frames: split", Valid_Split (Default_Split)
          and then Valid_Split ([16, 0, 0, 0, 0, 0, 0, 0])
          and then not Valid_Split ([16, 1, 0, 0, 0, 0, 0, 0]));
   Check ("frames: pointers wrap at 2**16",
          Advance (16#FFFE#, 5) = 3 and then Advance (0, 65_536) = 0);

   On_Spi.Open (Device, (Chip_Select_Line => 17, others => <>), DS);
   Check ("spi: the model is on a Keel.Device SPI handle",
          DS = Keel.Device.Ok);

   Net.Open (Me, St);
   Check ("open: no MAC address is Invalid_Config", St = Invalid_Config);
   Set_Hardware_Address (Net, MAC, St);
   Net.Open ((Me with delta Mode => DHCP), St);
   Check ("open: DHCP is Not_Supported in phase 1", St = Not_Supported);
   Set_Version (16#03#);
   Net.Open (Me, St);
   Check ("open: VERSIONR not 4 is Io_Error", St = Io_Error);
   Set_Version (16#04#);
   Set_Buffer_Split (Net, [16, 1, 0, 0, 0, 0, 0, 0], Default_Split, St);
   Check ("open: more than 16 KB is Invalid_Config", St = Invalid_Config);
   Set_Buffer_Split (Net, [4, 4, 4, 4, 0, 0, 0, 0], [4, 4, 4, 4, 0, 0, 0, 0],
                     St);
   Net.Open (Me, St);
   Check ("open", St = Ok and then Is_Open (Net));
   Check ("open: GAR, SUBR, SHAR, SIPR",
          Commons (1, 4) = SB'[192, 168, 1, 1]
          and then Commons (5, 8) = SB'[255, 255, 255, 0]
          and then Commons (9, 14) = Spi (Byte_Array (MAC))
          and then Commons (15, 18) = SB'[192, 168, 1, 20]);
   Check ("open: the buffer split", Register_Of (0, 16#1E#) = 4
          and then Register_Of (3, 16#1F#) = 4
          and then Register_Of (4, 16#1E#) = 0);
   Check ("open: link down", Link_State_Of (Net) = Link_Down);
   Set_Link (True);
   Net.Poll (0, St);
   Check ("poll: link up gives the static address",
          Link_State_Of (Net) = Address_Ready
          and then Address_Of (Net) = Me.Address);
   Set_Buffer_Split (Net, Default_Split, Default_Split, St);
   Check ("split: In_Use once open", St = In_Use);

   --  TCP
   Open_TCP (Net, T, Rx1'Access, Tx1'Access, St);
   Connect (Net, T, Server, 1883, St);
   Check ("tcp: connect writes Sn_MR, Sn_PORT, Sn_DIPR, Sn_DPORT",
          St = Ok and then Register_Of (0, 0) = 1
          and then Register_16_Of (0, 4) = 49_152
          and then Regs (0, 12, 15) = Spi (Byte_Array (Server))
          and then Register_16_Of (0, 16#10#) = 1883
          and then Register_Of (0, 3) = 16#15#);
   Net.Poll (0, St);
   Check ("tcp: SYN sent is Connecting", State_Of (Net, T) =
          Keel.Net.Backend.Connecting);
   Peer_Accept (0);
   Set_Pointers (0, 16#FFFE#);
   Net.Poll (0, St);
   Check ("tcp: established", State_Of (Net, T) = Keel.Net.Backend.Connected);
   Send (Net, T, Bytes ("hello"), Sent, St);
   Net.Poll (0, St);
   Check ("tcp: send across the pointer wrap",
          Sent = 5 and then Wire_Take (0) = Spi (Bytes ("hello"))
          and then Register_16_Of (0, 16#24#) = 3);
   Peer_Data (0, Spi (Bytes ("world")));
   Net.Poll (0, St);
   Receive (Net, T, Buf, Got, St);
   Check ("tcp: receive across the pointer wrap",
          St = Ok and then Got = 5 and then Buf (0 .. 4) = Bytes ("world")
          and then Register_16_Of (0, 16#28#) = 3);
   Send (Net, T, Bytes ("one"), Sent, St);
   Send (Net, T, Bytes ("two"), Sent, St);
   Net.Poll (0, St);
   Net.Poll (0, St);
   Check ("tcp: one SEND at a time, the next after SEND_OK",
          Wire_Take (0) = Spi (Bytes ("onetwo")));
   Peer_Data (0, Spi (Bytes ("bye")));
   Peer_Fin (0);
   Net.Poll (0, St);
   Receive (Net, T, Buf, Got, St);
   Check ("tcp: last bytes before the FIN", Got = 3);
   Net.Poll (0, St);
   Receive (Net, T, Buf, Got, St);
   Check ("tcp: then Connection_Closed", St = Connection_Closed);
   Close (Net, T, St);

   Open_TCP (Net, T2, Rx2'Access, Tx2'Access, St);
   Connect (Net, T2, Server, 80, St);
   Check ("tcp: the next local port", Register_16_Of (0, 4) = 49_153);
   Peer_Refuse (0);
   Net.Poll (0, St);
   Receive (Net, T2, Buf, Got, St);
   Check ("tcp: RST to SYN is Connection_Refused",
          State_Of (Net, T2) = Keel.Net.Backend.Failed
          and then St = Connection_Refused);
   Close (Net, T2, St);

   Open_TCP (Net, T2, Rx2'Access, Tx2'Access, St);
   Connect (Net, T2, Server, 80, St);
   Peer_Time_Out (0);
   Net.Poll (0, St);
   Receive (Net, T2, Buf, Got, St);
   Check ("tcp: ARP or TCP timeout is Timeout", St = Timeout);
   Close (Net, T2, St);

   Open_TCP (Net, T2, Rx2'Access, Tx2'Access, St);
   Connect (Net, T2, Server, 80, St);
   Peer_Accept (0);
   Net.Poll (0, St);
   Peer_Reset (0);
   Net.Poll (0, St);
   Send (Net, T2, [1], Sent, St);
   Check ("tcp: reset", St = Connection_Reset);
   Close (Net, T2, St);

   --  UDP
   Open_UDP (Net, U, 5000, URx'Access, UTx'Access, St);
   Check ("udp: open, Sn_MR UDP, SOCK_UDP", St = Ok
          and then Register_Of (0, 0) = 2 and then Register_Of (0, 3) = 16#22#
          and then Register_16_Of (0, 4) = 5000);
   Send_To (Net, U, Bytes ("ping"), [192, 168, 1, 1], 53, St);
   Net.Poll (0, St);
   Check ("udp: sent to Sn_DIPR:Sn_DPORT",
          Wire_Take (0) = Spi (Bytes ("ping"))
          and then Regs (0, 12, 15) = SB'[192, 168, 1, 1]
          and then Register_16_Of (0, 16#10#) = 53);
   Peer_Datagram (0, [10, 0, 0, 7], 4000, Spi (Bytes ("pong!")));
   Peer_Datagram (0, [10, 0, 0, 8], 4001, Spi (Bytes ("ok")));
   Net.Poll (0, St);
   Receive_From (Net, U, Buf, Got, From, Port, St);
   Check ("udp: first datagram and its sender",
          St = Ok and then Got = 5 and then Buf (0 .. 4) = Bytes ("pong!")
          and then From = [10, 0, 0, 7] and then Port = 4000);
   Receive_From (Net, U, Buf, Got, From, Port, St);
   Check ("udp: second", Got = 2 and then Port = 4001);
   Close (Net, U, St);

   --  Sockets with buffers: four in this split
   declare
      Many : array (1 .. 5) of UDP_Socket;
      Statuses : array (1 .. 5) of Net_Status;
   begin
      for K in Many'Range loop
         Open_UDP (Net, Many (K), Port_Number (6000 + K), URx'Access,
                   UTx'Access, Statuses (K));
      end loop;
      Check ("slots: only sockets with buffers are used",
             Statuses (4) = Ok and then Statuses (5) = No_Resources);
      for K in 1 .. 4 loop
         Close (Net, Many (K), St);
      end loop;
   end;

   Net.Close (St);
   Check ("close", St = Ok and then not Is_Open (Net));
   Check ("frames: every register access was a held frame",
          Frames_Of > 0);

   Put_Line (Natural'Image (Passed) & " passed," & Natural'Image (Failed)
             & " failed");
   if Failed > 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end W5500_Host;
