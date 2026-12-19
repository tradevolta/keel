--  SPDX-License-Identifier: Apache-2.0
--  Library-level socket buffers and sockets for lwip_host
with Keel.Net; use Keel.Net;
with Keel.Net.LWIP;
with Keel.Net.LWIP_Peer;
with Virtual_Wire; use Virtual_Wire;
with Keel.Net.Sockets; use Keel.Net.Sockets;
with Keel.Net.TCP_Streams;
with Keel.Net.TLS;

package Rig is
   Port_1 : aliased Wire_Port (Port_A);
   Port_2 : aliased Wire_Port (Port_B);
   A : aliased Keel.Net.LWIP.LWIP_Handle (Port_1'Access);
   B : aliased Keel.Net.LWIP_Peer.LWIP_Handle (Port_2'Access);
   A_Rx1 : aliased Byte_Array := [0 .. 2047 => 0];
   A_Rx2 : aliased Byte_Array := [0 .. 2047 => 0];
   A_Rx3 : aliased Byte_Array := [0 .. 2047 => 0];
   A_Rx4 : aliased Byte_Array := [0 .. 2047 => 0];
   A_Tx1 : aliased Byte_Array := [0 .. 2047 => 0];
   A_Tx2 : aliased Byte_Array := [0 .. 2047 => 0];
   A_Tx3 : aliased Byte_Array := [0 .. 2047 => 0];
   A_Tx4 : aliased Byte_Array := [0 .. 2047 => 0];
   B_Rx1 : aliased Byte_Array := [0 .. 2047 => 0];
   B_Rx2 : aliased Byte_Array := [0 .. 2047 => 0];
   B_Rx3 : aliased Byte_Array := [0 .. 2047 => 0];
   B_Rx4 : aliased Byte_Array := [0 .. 2047 => 0];
   B_Tx1 : aliased Byte_Array := [0 .. 2047 => 0];
   B_Tx2 : aliased Byte_Array := [0 .. 2047 => 0];
   B_Tx3 : aliased Byte_Array := [0 .. 2047 => 0];
   B_Tx4 : aliased Byte_Array := [0 .. 2047 => 0];
   U_A_Rx : aliased Byte_Array := [0 .. 2047 => 0];
   U_A_Tx : aliased Byte_Array := [0 .. 2047 => 0];
   U_B_Rx : aliased Byte_Array := [0 .. 2047 => 0];
   U_B_Tx : aliased Byte_Array := [0 .. 2047 => 0];

   L1, C1 : TCP_Socket;
   LS : array (1 .. 3) of TCP_Socket;
   CS : array (1 .. 3) of TCP_Socket;
   UA, UB : UDP_Socket;
   DHCP_Rx, DHCP_Tx : aliased Byte_Array := [0 .. 2047 => 0];
   DHCP_S : UDP_Socket;
   Cfg_A_DHCP : constant Settings :=
     (Mode => DHCP, others => <>);
   Lease : constant IPv4_Address := [192, 168, 7, 50];
   T_A_Rx, T_A_Tx : aliased Byte_Array := [0 .. 4095 => 0];
   Client_TCP : aliased Keel.Net.TCP_Streams.TCP_Stream (A'Access);
   Client_TLS : Keel.Net.TLS.TLS_Stream (Client_TCP'Access);
end Rig;
