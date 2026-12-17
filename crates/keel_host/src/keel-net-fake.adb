--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.Fake is

   procedure Take_From
     (Q : in out Byte_Queue; Into : out Byte_Array; Got : out Natural;
      Limit : Natural) is
   begin
      Into := [others => 0];
      Got := Natural'Min (Natural'Min (Into'Length, Q.Count), Limit);
      Into (Into'First .. Into'First + Got - 1) := Q.Data (0 .. Got - 1);
      Q.Data (0 .. Q.Count - Got - 1) := Q.Data (Got .. Q.Count - 1);
      Q.Count := Q.Count - Got;
   end Take_From;

   procedure Add_To
     (Q : in out Byte_Queue; From : Byte_Array; Taken : out Natural;
      Limit : Natural) is
   begin
      Taken := Natural'Min (Natural'Min (From'Length, Peer_Capacity - Q.Count),
                            Limit);
      Q.Data (Q.Count .. Q.Count + Taken - 1) :=
        From (From'First .. From'First + Taken - 1);
      Q.Count := Q.Count + Taken;
   end Add_To;

   overriding procedure Open
     (N : in out Network; Config : Settings; Stat : out Net_Status) is
   begin
      if Is_Open (N) then
         Stat := In_Use;
         return;
      end if;
      if Config.Mode = Static and then Config.Address = Any_Address then
         Stat := Invalid_Config;
         return;
      end if;
      Mark_Open (N, Config);
      if not N.Link_Up then
         Set_Link_State (N, Link_Down, Any_Address);
      elsif Config.Mode = Static then
         Set_Link_State (N, Address_Ready, Config.Address);
      else
         Set_Link_State (N, Link_Up, Any_Address);
      end if;
      Stat := Ok;
   end Open;

   overriding procedure Close (N : in out Network; Stat : out Net_Status) is
   begin
      if not Is_Open (N) then
         Stat := Not_Open;
         return;
      end if;
      Mark_Closed (N);
      N.Peers := [others => <>];
      Stat := Ok;
   end Close;

   overriding procedure Poll
     (N : in out Network; Now : Keel.Time.Time; Stat : out Net_Status)
   is
      pragma Unreferenced (Now);
   begin
      if not Is_Open (N) then
         Stat := Not_Open;
         return;
      end if;
      N.Polls := N.Polls + 1;
      if not N.Link_Up then
         Set_Link_State (N, Link_Down, Any_Address);
      elsif Link_State_Of (N) /= Address_Ready then
         if Settings_Of (N).Mode = DHCP then
            if Link_State_Of (N) = Link_Up then
               Set_Link_State (N, Address_Ready, Fake_Lease);
            else
               Set_Link_State (N, Link_Up, Any_Address);
            end if;
         else
            Set_Link_State (N, Address_Ready, Settings_Of (N).Address);
         end if;
      end if;
      --  Connects started since the last Poll complete now
      for P of N.Peers loop
         if P.Used and then P.State = Connecting then
            if N.Refuse_Next then
               P.State := Failed;
               P.Reason := Connection_Refused;
               N.Refuse_Next := False;
            elsif Link_State_Of (N) /= Address_Ready then
               P.State := Failed;
               P.Reason := Unreachable;
            else
               P.State := Connected;
            end if;
         end if;
      end loop;
      Service (N);
      Stat := Ok;
   end Poll;

   overriding procedure Acquire_Slot
     (B : in out Network; Kind : Transport;
      Slot : out Socket_Slot; Stat : out Net_Status) is
   begin
      for S in 1 .. B.Hw_Slots loop
         if not B.Peers (S).Used then
            B.Peers (S) := (Used => True, Kind => Kind, State => Opening,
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
     (B : in out Network; Slot : Valid_Slot; Stat : out Net_Status) is
   begin
      B.Peers (Slot).Used := False;
      Stat := Ok;
   end Release_Slot;

   overriding procedure Start_Connect
     (B : in out Network; Slot : Valid_Slot;
      To : IPv4_Address; Port : Port_Number; Stat : out Net_Status) is
   begin
      B.Peers (Slot).Remote := To;
      B.Peers (Slot).Remote_Port := Port;
      B.Peers (Slot).Local_Port := 49_152 + Port_Number (Slot);
      B.Peers (Slot).State := Connecting;
      Stat := Ok;
   end Start_Connect;

   overriding procedure Start_Listen
     (B : in out Network; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status) is
   begin
      B.Peers (Slot).Local_Port := Port;
      B.Peers (Slot).State := Listening;
      Stat := Ok;
   end Start_Listen;

   overriding procedure Bind_UDP
     (B : in out Network; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status) is
   begin
      B.Peers (Slot).Local_Port := Port;
      B.Peers (Slot).State := Connected;
      Stat := Ok;
   end Bind_UDP;

   overriding procedure Start_Close
     (B : in out Network; Slot : Valid_Slot; Stat : out Net_Status) is
   begin
      B.Peers (Slot).State := Closed;
      Stat := Ok;
   end Start_Close;

   overriding procedure Slot_State
     (B : in out Network; Slot : Valid_Slot;
      State : out Socket_State; Reason : out Net_Status)
   is
      P : Fake_Slot renames B.Peers (Slot);
   begin
      if P.Kind = TCP and then P.State = Connected and then P.Peer_Closed
        and then P.To_Device.Count = 0
      then
         P.State := Closed;
      end if;
      State := P.State;
      Reason := P.Reason;
   end Slot_State;

   overriding procedure Pull
     (B : in out Network; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural; Stat : out Net_Status) is
   begin
      Take_From (B.Peers (Slot).To_Device, Into, Got, B.Chunk);
      Stat := Ok;
   end Pull;

   overriding procedure Push
     (B : in out Network; Slot : Valid_Slot;
      From : Byte_Array; Sent : out Natural; Stat : out Net_Status) is
   begin
      if B.Peers (Slot).State /= Connected then
         Sent := 0;
         Stat := Not_Connected;
         return;
      end if;
      Add_To (B.Peers (Slot).From_Device, From, Sent, B.Chunk);
      Stat := Ok;
   end Push;

   overriding procedure Pending_Datagram
     (B : in out Network; Slot : Valid_Slot; Size : out Natural) is
   begin
      Size := (if B.Peers (Slot).In_Count > 0
               then B.Peers (Slot).Grams_In (1).Size else 0);
   end Pending_Datagram;

   overriding procedure Pull_Datagram
     (B : in out Network; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural;
      From : out IPv4_Address; Port : out Port_Number;
      Stat : out Net_Status)
   is
      P : Fake_Slot renames B.Peers (Slot);
   begin
      Into := [others => 0];
      if P.In_Count = 0 then
         Got := 0;
         From := Any_Address;
         Port := 0;
         Stat := Would_Block;
         return;
      end if;
      declare
         G : constant Datagram := P.Grams_In (1);
      begin
         Got := Natural'Min (G.Size, Into'Length);
         Into (Into'First .. Into'First + Got - 1) := G.Data (0 .. Got - 1);
         From := G.Addr;
         Port := G.Port;
      end;
      P.Grams_In (1 .. Queue_Length - 1) := P.Grams_In (2 .. Queue_Length);
      P.In_Count := P.In_Count - 1;
      Stat := Ok;
   end Pull_Datagram;

   overriding procedure Push_Datagram
     (B : in out Network; Slot : Valid_Slot;
      Data : Byte_Array; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status)
   is
      P : Fake_Slot renames B.Peers (Slot);
   begin
      if Data'Length > Max_Datagram then
         Stat := Protocol_Error;
      elsif P.Out_Count = Queue_Length then
         Stat := Would_Block;
      else
         P.Out_Count := P.Out_Count + 1;
         P.Grams_Out (P.Out_Count).Size := Data'Length;
         P.Grams_Out (P.Out_Count).Data (0 .. Data'Length - 1) := Data;
         P.Grams_Out (P.Out_Count).Addr := To;
         P.Grams_Out (P.Out_Count).Port := Port;
         Stat := Ok;
      end if;
   end Push_Datagram;

   procedure Set_Chunk (N : in out Network; Bytes : Positive) is
   begin
      N.Chunk := Bytes;
   end Set_Chunk;

   procedure Set_Slots (N : in out Network; Count : Socket_Slot) is
   begin
      N.Hw_Slots := Count;
   end Set_Slots;

   procedure Refuse_Next_Connect (N : in out Network) is
   begin
      N.Refuse_Next := True;
   end Refuse_Next_Connect;

   procedure Set_Link (N : in out Network; Up : Boolean) is
   begin
      N.Link_Up := Up;
   end Set_Link;

   procedure Peer_Send
     (N : in out Network; Slot : Valid_Slot; Data : Byte_Array)
   is
      Taken : Natural;
   begin
      Add_To (N.Peers (Slot).To_Device, Data, Taken, Natural'Last);
   end Peer_Send;

   procedure Peer_Take
     (N : in out Network; Slot : Valid_Slot;
      Data : out Byte_Array; Got : out Natural) is
   begin
      Take_From (N.Peers (Slot).From_Device, Data, Got, Natural'Last);
   end Peer_Take;

   function Peer_Pending (N : Network; Slot : Valid_Slot) return Natural is
     (N.Peers (Slot).From_Device.Count);

   procedure Peer_Close (N : in out Network; Slot : Valid_Slot) is
   begin
      N.Peers (Slot).Peer_Closed := True;
   end Peer_Close;

   procedure Peer_Reset (N : in out Network; Slot : Valid_Slot) is
   begin
      N.Peers (Slot).State := Failed;
      N.Peers (Slot).Reason := Connection_Reset;
      N.Peers (Slot).To_Device.Count := 0;
   end Peer_Reset;

   procedure Peer_Connect (N : in out Network; Slot : Valid_Slot) is
   begin
      if N.Peers (Slot).State = Listening then
         N.Peers (Slot).State := Connected;
         N.Peers (Slot).Remote := [192, 168, 1, 99];
         N.Peers (Slot).Remote_Port := 50_000;
      end if;
   end Peer_Connect;

   procedure Peer_Send_Datagram
     (N : in out Network; Slot : Valid_Slot; Data : Byte_Array;
      From : IPv4_Address; Port : Port_Number)
   is
      P : Fake_Slot renames N.Peers (Slot);
   begin
      if P.In_Count < Queue_Length and then Data'Length <= Max_Datagram then
         P.In_Count := P.In_Count + 1;
         P.Grams_In (P.In_Count).Size := Data'Length;
         P.Grams_In (P.In_Count).Data (0 .. Data'Length - 1) := Data;
         P.Grams_In (P.In_Count).Addr := From;
         P.Grams_In (P.In_Count).Port := Port;
      end if;
   end Peer_Send_Datagram;

   procedure Peer_Take_Datagram
     (N : in out Network; Slot : Valid_Slot;
      Data : out Byte_Array; Got : out Natural;
      To : out IPv4_Address; Port : out Port_Number)
   is
      P : Fake_Slot renames N.Peers (Slot);
   begin
      Data := [others => 0];
      if P.Out_Count = 0 then
         Got := 0;
         To := Any_Address;
         Port := 0;
         return;
      end if;
      Got := Natural'Min (P.Grams_Out (1).Size, Data'Length);
      Data (Data'First .. Data'First + Got - 1) :=
        P.Grams_Out (1).Data (0 .. Got - 1);
      To := P.Grams_Out (1).Addr;
      Port := P.Grams_Out (1).Port;
      P.Grams_Out (1 .. Queue_Length - 1) := P.Grams_Out (2 .. Queue_Length);
      P.Out_Count := P.Out_Count - 1;
   end Peer_Take_Datagram;

   function Remote_Of (N : Network; Slot : Valid_Slot) return IPv4_Address is
     (N.Peers (Slot).Remote);
   function Remote_Port_Of (N : Network; Slot : Valid_Slot) return Port_Number is
     (N.Peers (Slot).Remote_Port);
   function Local_Port_Of (N : Network; Slot : Valid_Slot) return Port_Number is
     (N.Peers (Slot).Local_Port);
   function Polls_Of (N : Network) return Natural is (N.Polls);
end Keel.Net.Fake;
