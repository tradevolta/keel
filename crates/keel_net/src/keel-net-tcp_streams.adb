--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.TCP_Streams is
   use type Sockets.Socket_State;

   procedure Open
     (S : in out TCP_Stream; Rx, Tx : Buffer_Access; Stat : out Net_Status)
   is
   begin
      Sockets.Open_TCP (S.Net.all, S.Socket, Rx, Tx, Stat);
   end Open;

   procedure Connect
     (S : in out TCP_Stream; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status) is
   begin
      Sockets.Connect (S.Net.all, S.Socket, To, Port, Stat);
   end Connect;

   procedure Close (S : in out TCP_Stream; Stat : out Net_Status) is
   begin
      Sockets.Close (S.Net.all, S.Socket, Stat);
   end Close;

   function State_Of (S : TCP_Stream) return Sockets.Socket_State is
     (Sockets.State_Of (S.Net.all, S.Socket));
   function Slot_Of (S : TCP_Stream) return Socket_Slot is
     (Sockets.Slot_Of (S.Socket));

   overriding procedure Read
     (S : in out TCP_Stream; Data : out Byte_Array;
      Got : out Natural; Stat : out Net_Status) is
   begin
      Sockets.Receive (S.Net.all, S.Socket, Data, Got, Stat);
      if Stat /= Ok then
         Got := 0;
      end if;
   end Read;

   overriding procedure Write
     (S : in out TCP_Stream; Data : Byte_Array;
      Sent : out Natural; Stat : out Net_Status) is
   begin
      Sockets.Send (S.Net.all, S.Socket, Data, Sent, Stat);
      if Stat /= Ok then
         Sent := 0;
      end if;
   end Write;

   overriding function Is_Open (S : TCP_Stream) return Boolean is
     (State_Of (S) = Sockets.Socket_State'(Connected));
   overriding function Available_Of (S : TCP_Stream) return Natural is
     (Sockets.Available_Of (S.Net.all, S.Socket));
   overriding function Space_Of (S : TCP_Stream) return Natural is
     (Sockets.Space_Of (S.Net.all, S.Socket));
end Keel.Net.TCP_Streams;
