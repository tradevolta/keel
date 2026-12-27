--  SPDX-License-Identifier: Apache-2.0
with Keel.Device;
with Keel.GPIO;
with Keel.Net.Coprocessor_Commands;
with Keel.Net.Coprocessor_Frames;   use Keel.Net.Coprocessor_Frames;
with Keel.Net.Coprocessor_Link;     use Keel.Net.Coprocessor_Link;

package body Keel.Net.Coprocessor is
   use type Keel.Device.Status;
   use type Keel.GPIO.Level;
   use type Keel.Time.Time;
   use type Interfaces.Unsigned_16;
   use type Byte;
   package Cmd renames Keel.Net.Coprocessor_Commands;
   package SPI renames Keel.Device.SPI_Bus;
   package GPIO renames Keel.Device.GPIO;

   procedure Exchange
     (N : in out Coprocessor_Handle; Now : Keel.Time.Time;
      Stat : out Net_Status);
   procedure Note_Reply (N : in out Coprocessor_Handle; Reply : Frame);

   function Slot_Byte (S : Valid_Slot) return Byte is (Byte (S));

   function Ready_Now (N : in out Coprocessor_Handle) return Boolean is
      V : Keel.Device.Pin_Value;
      S : Keel.Device.Status;
   begin
      if not GPIO.Is_Open (N.Ready.all) then
         return False;
      end if;
      GPIO.Read (N.Ready.all, V, S);
      return S = Keel.Device.Ok and then V = Keel.GPIO.High;
   end Ready_Now;

   procedure Queue
     (N : in out Coprocessor_Handle; Command : Interfaces.Unsigned_16;
      Payload : Payload_Buffer; Length : Payload_Length;
      Stat : out Net_Status) is
   begin
      if not Is_Open (N) then
         Stat := Not_Open;
         return;
      end if;
      Queue_Request (N.Link, Command, Payload, Length, N.Last_Now, Stat);
   end Queue;

   --  One request, one SPI transfer: the fake (and a coprocessor that
   --  answers while selected) returns the reply in the same clocking.
   procedure Transact
     (N : in out Coprocessor_Handle; Command : Interfaces.Unsigned_16;
      Payload : Payload_Buffer; Length : Payload_Length;
      Reply : out Frame; Stat : out Net_Status)
   is
      Have : Boolean;
   begin
      Reply := (Kind => Nak, Seq => 0, Command => 0, Length => 0,
                Payload => [others => 0]);
      Queue (N, Command, Payload, Length, Stat);
      if Stat /= Ok then
         return;
      end if;
      --  First clock sends the request; the coprocessor prepares the
      --  reply and raises data-ready; the second clock reads it.
      for Step in 1 .. 4 loop
         Exchange (N, N.Last_Now, Stat);
         exit when Stat /= Ok or else Reply_Ready (N.Link)
           or else Timed_Out (N.Link);
      end loop;
      if Stat /= Ok then
         return;
      end if;
      if Reply_Ready (N.Link) then
         Take_Reply (N.Link, Reply, Have);
         if Have then
            Note_Reply (N, Reply);
         end if;
         if Have and then Reply.Kind = Nak then
            Stat := Protocol_Error;
         elsif Have then
            Stat := Ok;
         else
            Stat := Would_Block;
         end if;
      elsif Timed_Out (N.Link) then
         Stat := Timeout;
      else
         Stat := Would_Block;
      end if;
   end Transact;

   procedure Apply_Event (N : in out Coprocessor_Handle; F : Frame) is
      Slot : Byte;
      Reason : Byte;
      Ok : Boolean;
      S : Valid_Slot;
      First, Last : Natural;
      From : IPv4_Address;
      Port : Port_Number;
      Info : Cmd.Net_Info;
   begin
      if F.Command = Cmd.Sock_Connected then
         Cmd.Get_Event_Status (F.Payload, F.Length, Slot, Reason, Ok);
         if Ok then
            S := Valid_Slot (Slot);
            if Reason = 0 then
               N.Holds (S).State := Connected;
               N.Holds (S).Reason := Keel.Net.Ok;
            else
               N.Holds (S).State := Failed;
               N.Holds (S).Reason :=
                 (if Reason = 1 then Connection_Refused
                  elsif Reason = 2 then Keel.Net.Timeout
                  else Connection_Reset);
            end if;
         end if;
      elsif F.Command = Cmd.Sock_Closed then
         Cmd.Get_Event_Status (F.Payload, F.Length, Slot, Reason, Ok);
         if Ok then
            S := Valid_Slot (Slot);
            N.Holds (S).State := Closed;
            N.Holds (S).Reason :=
              (if Reason = 0 then Connection_Closed
               else Connection_Reset);
         end if;
      elsif F.Command = Cmd.Sock_Data then
         Cmd.Get_Sock_Send (F.Payload, F.Length, Slot, First, Last, Ok);
         if Ok then
            S := Valid_Slot (Slot);
            if N.Holds (S).Kind = UDP then
               Cmd.Get_UDP (F.Payload, F.Length, Slot, From, Port,
                        First, Last, Ok);
               if Ok then
                  N.Holds (S).U_From := From;
                  N.Holds (S).U_Port := Port;
                  N.Holds (S).U_Len :=
                    (if Last >= First then Last - First + 1 else 0);
                  N.Holds (S).Has_UDP := True;
                  declare
                     NBytes : constant Natural := N.Holds (S).U_Len;
                  begin
                     for I in 0 .. NBytes - 1 loop
                        exit when I > Max_Hold - 1;
                        N.Holds (S).Rx (I) := F.Payload (First + I);
                     end loop;
                     N.Holds (S).Rx_Len := Natural'Min (NBytes, Max_Hold);
                  end;
               end if;
            else
               declare
                  NBytes : constant Natural :=
                    (if Last >= First then Last - First + 1 else 0);
                  Room : constant Natural := Max_Hold - N.Holds (S).Rx_Len;
                  Take : constant Natural := Natural'Min (NBytes, Room);
               begin
                  for I in 0 .. Take - 1 loop
                     N.Holds (S).Rx (N.Holds (S).Rx_Len + I) :=
                       F.Payload (First + I);
                  end loop;
                  N.Holds (S).Rx_Len := N.Holds (S).Rx_Len + Take;
               end;
            end if;
         end if;
      elsif F.Command = Cmd.Net_Up then
         Cmd.Get_Net (F.Payload, F.Length, Info, Ok);
         if Ok then
            Set_Link_State (N, Address_Ready, Info.Address);
         else
            Set_Link_State (N, Link_Up, Any_Address);
         end if;
      elsif F.Command = Cmd.Net_Down then
         Set_Link_State (N, Link_Down, Any_Address);
      elsif F.Command = Cmd.Booted then
         N.Hello_Done := False;
         Set_Link_State (N, Link_Down, Any_Address);
      elsif F.Command = Cmd.Matter_Attribute_Written
        or else F.Command = Cmd.Matter_Commissioned
        or else F.Command = Cmd.Matter_Command
      then
         N.Matter_Have := True;
         N.Matter_Cmd := F.Command;
         N.Matter_Pay := F.Payload;
         N.Matter_Len := F.Length;
      end if;
   end Apply_Event;

   procedure Note_Reply (N : in out Coprocessor_Handle; Reply : Frame) is
      Info : Cmd.Hello_Info;
      Net  : Cmd.Net_Info;
      Ok   : Boolean;
   begin
      if Reply.Kind /= Response then
         return;
      end if;
      if Reply.Command = Cmd.Hello then
         Cmd.Get_Hello (Reply.Payload, Reply.Length, Info, Ok);
         if Ok and then Info.Version = Protocol_Version
           and then Natural (Info.Max_Frame) >= Overhead
         then
            N.Hello_Done := True;
            Mark_Ready (N.Link);
         end if;
      elsif Reply.Command = Cmd.Cmd_Net_Status then
         Cmd.Get_Net (Reply.Payload, Reply.Length, Net, Ok);
         if Ok then
            Set_Link_State
              (N,
               (case Net.Link is
                   when 2 => Address_Ready,
                   when 1 => Link_Up,
                   when others => Link_Down),
               Net.Address);
         end if;
      elsif Reply.Command = Cmd.Matter_Start
        or else Reply.Command = Cmd.Matter_Set_Attribute
        or else Reply.Command = Cmd.Matter_Get_Attribute
        or else Reply.Command = Cmd.Matter_Open_Commissioning
        or else Reply.Command = Cmd.Matter_Factory_Reset
      then
         N.Matter_Have := True;
         N.Matter_Cmd := Reply.Command;
         N.Matter_Pay := Reply.Payload;
         N.Matter_Len := Reply.Length;
      end if;
   end Note_Reply;

   procedure Exchange
     (N : in out Coprocessor_Handle; Now : Keel.Time.Time;
      Stat : out Net_Status)
   is
      Out_F, In_F : Frame;
      Have : Boolean;
      Tx, Rx : Byte_Array (0 .. Max_Frame - 1) := [others => 0];
      Tx_SPI, Rx_SPI : SPI.Byte_Array (0 .. Max_Frame - 1);
      Len : Natural;
      Enc : Net_Status;
      Dec : Decode_Status;
      Consumed : Natural;
      DS : Keel.Device.Status;
      Ev : Frame;
   begin
      Tick (N.Link, Now);
      if Timed_Out (N.Link) then
         Stat := Keel.Net.Timeout;
         return;
      end if;

      Outbound (N.Link, Out_F, Have);
      if not Have and then not Ready_Now (N) then
         Stat := Ok;
         return;
      end if;

      Tx := [others => 0];
      if Have then
         Encode (Out_F, Tx, Len, Enc);
         if Enc /= Ok then
            Stat := Enc;
            return;
         end if;
      end if;
      for I in Tx'Range loop
         Tx_SPI (I) := SPI.Byte (Tx (I));
      end loop;
      N.Bus.Transfer (Tx_SPI, Rx_SPI, DS);
      if DS /= Keel.Device.Ok then
         Stat := To_Net_Status (DS);
         return;
      end if;
      if Have and then Out_F.Kind = Ack then
         Note_Sent (N.Link);
      end if;
      for I in Rx'Range loop
         Rx (I) := Byte (Rx_SPI (I));
      end loop;

      Decode (Rx, In_F, Consumed, Dec);
      if Dec = Ok then
         On_Frame (N.Link, In_F, Now);
      elsif Dec /= Need_More then
         Note_Drop (N.Link);
         if Consumed > 0 and then Consumed < Rx'Length then
            declare
               Rest : Byte_Array (0 .. Rx'Length - Consumed - 1);
               C2 : Natural;
            begin
               for I in Rest'Range loop
                  Rest (I) := Rx (Consumed + I);
               end loop;
               Decode (Rest, In_F, C2, Dec);
               if Dec = Ok then
                  On_Frame (N.Link, In_F, Now);
               elsif Dec /= Need_More then
                  Note_Drop (N.Link);
               end if;
            end;
         end if;
      end if;

      while Event_Ready (N.Link) loop
         Take_Event (N.Link, Ev, Have);
         exit when not Have;
         Apply_Event (N, Ev);
      end loop;

      Stat := Ok;
   end Exchange;

   overriding procedure Open
     (N : in out Coprocessor_Handle; Config : Settings; Stat : out Net_Status)
   is
      P : Payload_Buffer;
      L : Payload_Length;
      Reply : Frame;
   begin
      if Is_Open (N) then
         Stat := In_Use;
         return;
      elsif not SPI.Is_Open (N.Bus.all) then
         Stat := Not_Open;
         return;
      elsif not GPIO.Is_Open (N.Ready.all) then
         Stat := Not_Open;
         return;
      end if;
      Start (N.Link, 0);
      N.Holds := [others => <>];
      N.Hello_Done := False;
      N.Matter_Have := False;
      N.Last_Now := 0;
      Mark_Open (N, Config);
      Cmd.Put_Hello (P, L, (others => <>));
      Transact (N, Cmd.Hello, P, L, Reply, Stat);
      if Stat = Would_Block then
         --  Handshake continues in Poll
         Stat := Ok;
      elsif Stat /= Ok or else not N.Hello_Done then
         if Stat = Ok then
            Stat := Protocol_Error;
         end if;
      end if;
   end Open;

   overriding procedure Close
     (N : in out Coprocessor_Handle; Stat : out Net_Status) is
   begin
      if not Is_Open (N) then
         Stat := Not_Open;
         return;
      end if;
      Close (N.Link);
      N.Holds := [others => <>];
      N.Hello_Done := False;
      Mark_Closed (N);
      Stat := Ok;
   end Close;

   overriding procedure Poll
     (N : in out Coprocessor_Handle; Now : Keel.Time.Time;
      Stat : out Net_Status)
   is
      P : Payload_Buffer;
      L : Payload_Length;
      Q : Net_Status;
      Reply : Frame;
      Have : Boolean;
   begin
      if not Is_Open (N) then
         Stat := Not_Open;
         return;
      end if;
      N.Last_Now := Now;
      --  Clock while a request is outstanding or the slave has data
      for Step in 1 .. 6 loop
         Exchange (N, Now, Stat);
         exit when Stat /= Ok;
         --  Keep clocking while a request or an event Ack is pending
         declare
            Dummy : Frame;
            Have_Out : Boolean;
         begin
            Outbound (N.Link, Dummy, Have_Out);
            exit when not Have_Out
              and then not Reply_Ready (N.Link);
         end;
      end loop;
      if Stat /= Ok then
         return;
      end if;
      if Reply_Ready (N.Link) then
         Take_Reply (N.Link, Reply, Have);
         if Have then
            Note_Reply (N, Reply);
         end if;
      end if;
      if not N.Hello_Done
        and then Keel.Net.Coprocessor_Link.Phase_Of (N.Link) /= Failed
        and then Keel.Net.Coprocessor_Link.Phase_Of (N.Link) /= Awaiting
      then
         Cmd.Put_Hello (P, L, (others => <>));
         Queue_Request (N.Link, Cmd.Hello, P, L, Now, Q);
      end if;
      if N.Hello_Done
        and then Keel.Net.Coprocessor_Link.Phase_Of (N.Link) = Ready
      then
         P := [others => 0];
         Queue_Request (N.Link, Cmd.Cmd_Net_Status, P, 0, Now, Q);
         if Q = Ok then
            for Step in 1 .. 4 loop
               Exchange (N, Now, Q);
               exit when Q /= Ok or else Reply_Ready (N.Link)
                 or else Timed_Out (N.Link);
            end loop;
            if Reply_Ready (N.Link) then
               Take_Reply (N.Link, Reply, Have);
               if Have then
                  Note_Reply (N, Reply);
               end if;
            end if;
         end if;
      end if;
      Service (N);
      Stat := Ok;
   end Poll;

   overriding procedure Acquire_Slot
     (B : in out Coprocessor_Handle; Kind : Transport;
      Slot : out Socket_Slot; Stat : out Net_Status)
   is
      P : Payload_Buffer;
      L : Payload_Length;
      Reply : Frame;
   begin
      if not B.Hello_Done then
         Slot := No_Slot;
         Stat := Not_Ready;
         return;
      end if;
      for S in Valid_Slot loop
         if not B.Holds (S).Used then
            Cmd.Put_Sock_Open (P, L, Slot_Byte (S),
                           (if Kind = TCP then 0 else 1), 0);
            Transact (B, Cmd.Sock_Open, P, L, Reply, Stat);
            if Stat /= Ok then
               Slot := No_Slot;
               return;
            end if;
            B.Holds (S) :=
              (Used => True, Kind => Kind,
               State => (if Kind = UDP then Connected else Opening),
               others => <>);
            Slot := S;
            Stat := Ok;
            return;
         end if;
      end loop;
      Slot := No_Slot;
      Stat := No_Resources;
   end Acquire_Slot;

   overriding procedure Release_Slot
     (B : in out Coprocessor_Handle; Slot : Valid_Slot; Stat : out Net_Status)
   is
      P : Payload_Buffer;
      L : Payload_Length;
      Reply : Frame;
   begin
      if B.Holds (Slot).Used then
         Cmd.Put_Slot (P, L, Slot_Byte (Slot));
         Transact (B, Cmd.Sock_Close, P, L, Reply, Stat);
      end if;
      B.Holds (Slot) := (others => <>);
      Stat := Ok;
   end Release_Slot;

   overriding procedure Start_Connect
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      To : IPv4_Address; Port : Port_Number; Stat : out Net_Status)
   is
      P : Payload_Buffer;
      L : Payload_Length;
      Reply : Frame;
   begin
      if not B.Holds (Slot).Used then
         Stat := Not_Connected;
         return;
      end if;
      Cmd.Put_Sock_Connect (P, L, Slot_Byte (Slot), To, Port);
      Transact (B, Cmd.Sock_Connect, P, L, Reply, Stat);
      if Stat = Ok then
         B.Holds (Slot).State := Connecting;
      end if;
   end Start_Connect;

   overriding procedure Start_Listen
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status)
   is
      P : Payload_Buffer;
      L : Payload_Length;
      Reply : Frame;
   begin
      Cmd.Put_Sock_Listen (P, L, Slot_Byte (Slot), Port);
      Transact (B, Cmd.Sock_Listen, P, L, Reply, Stat);
      if Stat = Ok then
         B.Holds (Slot).State := Listening;
      end if;
   end Start_Listen;

   overriding procedure Bind_UDP
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status) is
   begin
      B.Holds (Slot).State := Connected;
      Stat := Ok;
   end Bind_UDP;

   overriding procedure Start_Close
     (B : in out Coprocessor_Handle; Slot : Valid_Slot; Stat : out Net_Status)
   is
      P : Payload_Buffer;
      L : Payload_Length;
      Reply : Frame;
   begin
      Cmd.Put_Slot (P, L, Slot_Byte (Slot));
      Transact (B, Cmd.Sock_Close, P, L, Reply, Stat);
      if Stat = Ok then
         B.Holds (Slot).State := Closing;
      end if;
   end Start_Close;

   overriding procedure Slot_State
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      State : out Socket_State; Reason : out Net_Status) is
   begin
      State := B.Holds (Slot).State;
      Reason := B.Holds (Slot).Reason;
   end Slot_State;

   overriding procedure Pull
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural; Stat : out Net_Status)
   is
      Take : Natural;
   begin
      Into := [others => 0];
      Got := 0;
      if B.Holds (Slot).Kind /= TCP then
         Stat := Not_Supported;
         return;
      end if;
      Take := Natural'Min (Into'Length, B.Holds (Slot).Rx_Len);
      for I in 0 .. Take - 1 loop
         Into (Into'First + I) := B.Holds (Slot).Rx (I);
      end loop;
      if Take > 0 and then B.Holds (Slot).Rx_Len > Take then
         for I in 0 .. B.Holds (Slot).Rx_Len - Take - 1 loop
            B.Holds (Slot).Rx (I) := B.Holds (Slot).Rx (I + Take);
         end loop;
      end if;
      B.Holds (Slot).Rx_Len := B.Holds (Slot).Rx_Len - Take;
      Got := Take;
      if Take = 0 then
         if B.Holds (Slot).State = Closed then
            Stat := B.Holds (Slot).Reason;
            if Stat = Ok then
               Stat := Connection_Closed;
            end if;
         else
            Stat := Would_Block;
         end if;
      else
         Stat := Ok;
      end if;
   end Pull;

   overriding procedure Push
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      From : Byte_Array; Sent : out Natural; Stat : out Net_Status)
   is
      P : Payload_Buffer;
      L : Payload_Length;
      Reply : Frame;
      N : constant Natural := Natural'Min (From'Length, Cmd.Max_Sock_Data);
      Chunk : Byte_Array (0 .. Integer'Max (N, 1) - 1) := [others => 0];
   begin
      Sent := 0;
      if B.Holds (Slot).State /= Connected then
         Stat := Not_Connected;
         return;
      end if;
      if N = 0 then
         Stat := Ok;
         return;
      end if;
      for I in 0 .. N - 1 loop
         Chunk (I) := From (From'First + I);
      end loop;
      Cmd.Put_Sock_Send (P, L, Slot_Byte (Slot), Chunk (0 .. N - 1));
      Transact (B, Cmd.Sock_Send, P, L, Reply, Stat);
      if Stat = Ok then
         Sent := N;
      end if;
   end Push;

   overriding procedure Pending_Datagram
     (B : in out Coprocessor_Handle; Slot : Valid_Slot; Size : out Natural) is
   begin
      if B.Holds (Slot).Has_UDP then
         Size := B.Holds (Slot).U_Len;
      else
         Size := 0;
      end if;
   end Pending_Datagram;

   overriding procedure Pull_Datagram
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural;
      From : out IPv4_Address; Port : out Port_Number;
      Stat : out Net_Status)
   is
      Take : Natural;
   begin
      Into := [others => 0];
      Got := 0;
      From := Any_Address;
      Port := 0;
      if not B.Holds (Slot).Has_UDP then
         Stat := Would_Block;
         return;
      end if;
      Take := Natural'Min (Into'Length, B.Holds (Slot).U_Len);
      for I in 0 .. Take - 1 loop
         Into (Into'First + I) := B.Holds (Slot).Rx (I);
      end loop;
      Got := Take;
      From := B.Holds (Slot).U_From;
      Port := B.Holds (Slot).U_Port;
      B.Holds (Slot).Has_UDP := False;
      B.Holds (Slot).Rx_Len := 0;
      Stat := Ok;
   end Pull_Datagram;

   overriding procedure Push_Datagram
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      Data : Byte_Array; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status)
   is
      P : Payload_Buffer;
      L : Payload_Length;
      Reply : Frame;
      N : constant Natural := Natural'Min (Data'Length, Cmd.Max_UDP_Data);
      Chunk : Byte_Array (0 .. Integer'Max (N, 1) - 1) := [others => 0];
   begin
      if Data'Length > Cmd.Max_UDP_Data then
         Stat := No_Resources;
         return;
      end if;
      for I in 0 .. N - 1 loop
         Chunk (I) := Data (Data'First + I);
      end loop;
      if N = 0 then
         Cmd.Put_UDP (P, L, Slot_Byte (Slot), To, Port, Chunk (1 .. 0));
      else
         Cmd.Put_UDP (P, L, Slot_Byte (Slot), To, Port, Chunk (0 .. N - 1));
      end if;
      Transact (B, Cmd.UDP_Send_To, P, L, Reply, Stat);
   end Push_Datagram;

   function Handshake_Ready (N : Coprocessor_Handle) return Boolean is
     (N.Hello_Done);
   function Dropped_Of (N : Coprocessor_Handle) return Natural is
     (Keel.Net.Coprocessor_Link.Dropped_Of (N.Link));
   function Phase_Of (N : Coprocessor_Handle)
     return Keel.Net.Coprocessor_Link.Link_Phase is
     (Keel.Net.Coprocessor_Link.Phase_Of (N.Link));

   procedure Matter_Start
     (N : in out Coprocessor_Handle; Stat : out Net_Status)
   is
      P : constant Payload_Buffer := [others => 0];
      Reply : Frame;
   begin
      Transact (N, Cmd.Matter_Start, P, 0, Reply, Stat);
   end Matter_Start;

   procedure Matter_Set_Attribute
     (N : in out Coprocessor_Handle;
      Endpoint : Interfaces.Unsigned_16;
      Cluster, Attribute : Interfaces.Unsigned_32;
      Value : Byte_Array; Stat : out Net_Status)
   is
      P : Payload_Buffer;
      L : Payload_Length;
      Reply : Frame;
   begin
      if Value'Length > Cmd.Max_Attr then
         Stat := Invalid_Config;
         return;
      end if;
      Cmd.Put_Matter_Attr (P, L, Endpoint, Cluster, Attribute, Value);
      Transact (N, Cmd.Matter_Set_Attribute, P, L, Reply, Stat);
   end Matter_Set_Attribute;

   procedure Matter_Get_Attribute
     (N : in out Coprocessor_Handle;
      Endpoint : Interfaces.Unsigned_16;
      Cluster, Attribute : Interfaces.Unsigned_32;
      Stat : out Net_Status)
   is
      P : Payload_Buffer;
      L : Payload_Length;
      Reply : Frame;
      Empty : Byte_Array (1 .. 0);
   begin
      Cmd.Put_Matter_Attr (P, L, Endpoint, Cluster, Attribute, Empty);
      Transact (N, Cmd.Matter_Get_Attribute, P, L, Reply, Stat);
   end Matter_Get_Attribute;

   procedure Matter_Open_Commissioning
     (N : in out Coprocessor_Handle; Stat : out Net_Status)
   is
      P : constant Payload_Buffer := [others => 0];
      Reply : Frame;
   begin
      Transact (N, Cmd.Matter_Open_Commissioning, P, 0, Reply, Stat);
   end Matter_Open_Commissioning;

   procedure Matter_Factory_Reset
     (N : in out Coprocessor_Handle; Stat : out Net_Status)
   is
      P : constant Payload_Buffer := [others => 0];
      Reply : Frame;
   begin
      Transact (N, Cmd.Matter_Factory_Reset, P, 0, Reply, Stat);
   end Matter_Factory_Reset;

   procedure Next_Matter
     (N : Coprocessor_Handle;
      Command : out Interfaces.Unsigned_16;
      Payload : out Keel.Net.Coprocessor_Frames.Payload_Buffer;
      Length : out Keel.Net.Coprocessor_Frames.Payload_Length;
      Have : out Boolean) is
   begin
      Command := N.Matter_Cmd;
      Payload := N.Matter_Pay;
      Length := N.Matter_Len;
      Have := N.Matter_Have;
   end Next_Matter;

   procedure Provision_WiFi
     (N : in out Coprocessor_Handle; SSID, Key : Byte_Array;
      Stat : out Net_Status)
   is
      P : Payload_Buffer;
      L : Payload_Length;
      Reply : Frame;
   begin
      if SSID'Length not in 1 .. Cmd.Max_SSID
        or else (Key'Length /= 0 and then Key'Length not in 8 .. Cmd.Max_Key)
      then
         Stat := Invalid_Config;
         return;
      end if;
      Cmd.Put_WiFi (P, L, SSID, Key);
      Transact (N, Cmd.Provision_WiFi, P, L, Reply, Stat);
   end Provision_WiFi;
end Keel.Net.Coprocessor;
