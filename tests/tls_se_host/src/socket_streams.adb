--  SPDX-License-Identifier: Apache-2.0
with Ada.Streams; use Ada.Streams;

package body Socket_Streams is
   use GNAT.Sockets;

   procedure Connect (S : in out Socket_Stream; Port : Natural;
                      Done : out Boolean) is
      Address : constant Sock_Addr_Type :=
        (Family => Family_Inet, Addr => Loopback_Inet_Addr,
         Port => Port_Type (Port));
      Request : Request_Type := (Name => Non_Blocking_IO, Enabled => True);
   begin
      Create_Socket (S.Socket);
      Connect_Socket (S.Socket, Address);
      Set_Socket_Option (S.Socket, IP_Protocol_For_TCP_Level,
                         (Name => No_Delay, Enabled => True));
      Control_Socket (S.Socket, Request);
      S.Open := True;
      Done := True;
   exception
      when Socket_Error =>
         Close_Socket (S.Socket);
         S.Open := False;
         Done := False;
   end Connect;

   procedure Close (S : in out Socket_Stream) is
   begin
      if S.Open then
         Close_Socket (S.Socket);
         S.Open := False;
      end if;
   end Close;

   overriding procedure Read
     (S : in out Socket_Stream; Data : out Byte_Array; Got : out Natural;
      Stat : out Net_Status)
   is
      Item : Stream_Element_Array (1 .. Stream_Element_Offset (Data'Length));
      Last : Stream_Element_Offset;
   begin
      Data := [others => 0];
      Got := 0;
      if not S.Open then
         Stat := Not_Open;
         return;
      end if;
      if Data'Length = 0 then
         Stat := Would_Block;
         return;
      end if;
      Receive_Socket (S.Socket, Item, Last);
      if Last < Item'First then
         S.Open := False;
         Stat := Connection_Closed;
         return;
      end if;
      Got := Natural (Last);
      for K in 1 .. Got loop
         Data (Data'First + K - 1) := Byte (Item (Stream_Element_Offset (K)));
      end loop;
      Stat := Ok;
   exception
      when E : Socket_Error =>
         Got := 0;
         Stat := (if Resolve_Exception (E) = Resource_Temporarily_Unavailable
                  then Would_Block else Io_Error);
   end Read;

   overriding procedure Write
     (S : in out Socket_Stream; Data : Byte_Array; Sent : out Natural;
      Stat : out Net_Status)
   is
      Item : Stream_Element_Array (1 .. Stream_Element_Offset (Data'Length));
      Last : Stream_Element_Offset;
   begin
      Sent := 0;
      if not S.Open then
         Stat := Not_Open;
         return;
      end if;
      for K in Item'Range loop
         Item (K) := Stream_Element (Data (Data'First + Natural (K) - 1));
      end loop;
      Send_Socket (S.Socket, Item, Last);
      Sent := Natural (Last);
      Stat := (if Sent = 0 then Would_Block else Ok);
   exception
      when E : Socket_Error =>
         Sent := 0;
         Stat := (if Resolve_Exception (E) = Resource_Temporarily_Unavailable
                  then Would_Block else Io_Error);
   end Write;

   function Free_Port return Natural is
      Probe : Socket_Type;
      Port  : Natural;
   begin
      Create_Socket (Probe);
      Bind_Socket (Probe, (Family => Family_Inet, Addr => Loopback_Inet_Addr,
                           Port => 0));
      Port := Natural (Get_Socket_Name (Probe).Port);
      Close_Socket (Probe);
      return Port;
   end Free_Port;
end Socket_Streams;
