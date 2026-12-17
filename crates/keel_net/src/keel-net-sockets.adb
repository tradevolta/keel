--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.Sockets is

   procedure Open_TCP
     (N : in out Backend_Handle'Class; S : out TCP_Socket;
      Rx, Tx : Buffer_Access; Stat : out Net_Status) is
   begin
      Open_Slot (N, TCP, Rx, Tx, S.Slot, Stat);
   end Open_TCP;

   procedure Connect
     (N : in out Backend_Handle'Class; S : in out TCP_Socket;
      To : IPv4_Address; Port : Port_Number; Stat : out Net_Status) is
   begin
      Connect_Slot (N, S.Slot, To, Port, Stat);
   end Connect;

   procedure Listen
     (N : in out Backend_Handle'Class; S : in out TCP_Socket;
      Port : Port_Number; Stat : out Net_Status) is
   begin
      Listen_Slot (N, S.Slot, Port, Stat);
   end Listen;

   procedure Receive
     (N : in out Backend_Handle'Class; S : in out TCP_Socket;
      Data : out Byte_Array; Got : out Natural; Stat : out Net_Status) is
   begin
      Slot_Read (N, S.Slot, Data, Got, Stat);
   end Receive;

   procedure Send
     (N : in out Backend_Handle'Class; S : in out TCP_Socket;
      Data : Byte_Array; Sent : out Natural; Stat : out Net_Status) is
   begin
      Slot_Write (N, S.Slot, Data, Sent, Stat);
   end Send;

   procedure Close
     (N : in out Backend_Handle'Class; S : in out TCP_Socket;
      Stat : out Net_Status) is
   begin
      Close_Slot (N, S.Slot, Stat);
      S.Slot := No_Slot;
   end Close;

   function State_Of
     (N : Backend_Handle'Class; S : TCP_Socket) return Socket_State is
     (State_Of (N, S.Slot));
   function Available_Of
     (N : Backend_Handle'Class; S : TCP_Socket) return Natural is
     (Available_Of (N, S.Slot));
   function Space_Of
     (N : Backend_Handle'Class; S : TCP_Socket) return Natural is
     (Space_Of (N, S.Slot));

   procedure Open_UDP
     (N : in out Backend_Handle'Class; S : out UDP_Socket;
      Local_Port : Port_Number; Rx, Tx : Buffer_Access;
      Stat : out Net_Status)
   is
      St : Net_Status;
   begin
      Open_Slot (N, UDP, Rx, Tx, S.Slot, Stat);
      if Stat = Ok then
         Bind_Slot (N, S.Slot, Local_Port, Stat);
         if Stat /= Ok then
            Close_Slot (N, S.Slot, St);
            S.Slot := No_Slot;
         end if;
      end if;
   end Open_UDP;

   procedure Send_To
     (N : in out Backend_Handle'Class; S : in out UDP_Socket;
      Data : Byte_Array; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status) is
   begin
      Slot_Send_To (N, S.Slot, Data, To, Port, Stat);
   end Send_To;

   procedure Receive_From
     (N : in out Backend_Handle'Class; S : in out UDP_Socket;
      Data : out Byte_Array; Got : out Natural;
      From : out IPv4_Address; Port : out Port_Number;
      Stat : out Net_Status) is
   begin
      Slot_Receive_From (N, S.Slot, Data, Got, From, Port, Stat);
   end Receive_From;

   procedure Close
     (N : in out Backend_Handle'Class; S : in out UDP_Socket;
      Stat : out Net_Status) is
   begin
      Close_Slot (N, S.Slot, Stat);
      S.Slot := No_Slot;
   end Close;
end Keel.Net.Sockets;
