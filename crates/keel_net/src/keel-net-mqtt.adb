--  SPDX-License-Identifier: Apache-2.0
with Keel.Net.MQTT.Codec; use Keel.Net.MQTT.Codec;
with Keel.Net.MQTT.V5;

package body Keel.Net.MQTT
  with SPARK_Mode
is
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_16;
   use type Keel.Time.Time_Span;

   function Pending_Of (C : Client) return Natural is
      N : Natural := 0;
   begin
      for I in C.Pending'Range loop
         pragma Loop_Invariant (N < I);
         if C.Pending (I) /= 0 then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Pending_Of;

   procedure Next
     (C : Client; Topic_First, Topic_Last : out Natural;
      Payload_First, Payload_Last : out Natural; Found : out Boolean) is
   begin
      Found := C.Held;
      if Found then
         Topic_First := C.Topic_First;
         Topic_Last := C.Topic_First + C.Topic_Length - 1;
         Payload_First := C.Payload_First;
         Payload_Last := C.Payload_First + C.Payload_Length - 1;
      else
         Topic_First := 1;
         Topic_Last := 0;
         Payload_First := 1;
         Payload_Last := 0;
      end if;
   end Next;

   function Data_Of (C : Client; First, Last : Natural) return Byte_Array is
     (C.Rx (First .. Last));

   function Text_Of (C : Client; First, Last : Natural) return String is
      R : String (1 .. Last + 1 - First);
   begin
      for K in R'Range loop
         R (K) := Character'Val (C.Rx (First + K - 1));
      end loop;
      return R;
   end Text_Of;

   --  Remove the first N received bytes
   procedure Drop (C : in out Client; N : Natural)
     with Pre  => Valid (C) and then N <= C.Rx_Length and then not C.Held,
          Post => Valid (C) and then C.Rx_Length = C.Rx_Length'Old - N
                  and then not C.Held
                  and then C.State = C.State'Old
   is
      Left : constant Natural := C.Rx_Length - N;
   begin
      if N > 0 then
         for K in 1 .. Left loop
            C.Rx (K) := C.Rx (K + N);
         end loop;
         C.Rx_Length := Left;
         C.Held_Size := 0;
      end if;
   end Drop;

   procedure Release (C : in out Client) is
   begin
      if C.Held then
         C.Held := False;
         Drop (C, C.Held_Size);
      end if;
   end Release;

   procedure Fail
     (C : in out Client; Why : Net_Status; Stat : out Net_Status)
     with Pre  => Valid (C),
          Post => Valid (C) and then C.State = Failed
                  and then C.Held = C.Held'Old
                  and then C.Rx_Length = C.Rx_Length'Old
   is
   begin
      C.State := Failed;
      C.Waiting := False;
      Stat := Why;
   end Fail;

   --  Write what the stream takes of the send queue
   procedure Flush
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Now : Keel.Time.Time; Stat : out Net_Status)
     with Pre  => Valid (C) and then Now <= Keel.Time.Max_Clock,
          Post => Valid (C) and then C.State = C.State'Old
                  and then C.Held = C.Held'Old
                  and then C.Rx_Length = C.Rx_Length'Old
                  and then C.Tx_Length <= C.Tx_Length'Old
   is
      Sent : Natural;
   begin
      Stat := Ok;
      if C.Tx_Length = 0 then
         return;
      end if;
      Stream.Write (C.Tx (1 .. C.Tx_Length), Sent, Stat);
      if Stat = Would_Block then
         Stat := Ok;
      end if;
      if Stat /= Ok then
         return;
      end if;
      if Sent > 0 then
         for K in 1 .. C.Tx_Length - Sent loop
            C.Tx (K) := C.Tx (K + Sent);
         end loop;
         C.Tx_Length := C.Tx_Length - Sent;
         C.Last_Sent := Now;
      end if;
   end Flush;

   --  A packet built at the end of the send queue: Ok, No_Resources
   --  (it could never fit), Would_Block (not now) or Invalid_Config
   procedure Queued
     (C : in out Client; Length : Natural; Result : Codec_Status;
      Stat : out Net_Status)
     with Pre  => Valid (C) and then Length <= C.Tx_Size - C.Tx_Length
                  and then (if Result /= Ok then Length = 0),
          Post => Valid (C) and then C.State = C.State'Old
   is
   begin
      case Result is
         when Ok =>
            C.Tx_Length := C.Tx_Length + Length;
            Stat := Ok;
         when No_Room =>
            Stat := (if C.Tx_Length = 0 then No_Resources else Would_Block);
         when others =>
            Stat := Invalid_Config;
      end case;
   end Queued;

   function Free_Id (C : Client) return Boolean is
     (for some I in C.Pending'Range => C.Pending (I) = 0);

   --  A packet identifier not in use, never 0 [MQTT-2.3.1-1]
   procedure New_Id (C : in out Client; Id : out Interfaces.Unsigned_16)
     with Pre  => Valid (C),
          Post => Valid (C) and then Id /= 0 and then C.State = C.State'Old
                  and then C.Tx_Length = C.Tx_Length'Old
   is
      In_Use : Boolean;
   begin
      Id := 1;
      for Try in 1 .. C.Max_Pending + 2 loop
         C.Last_Id := (if C.Last_Id = Interfaces.Unsigned_16'Last then 1
                       else C.Last_Id + 1);
         Id := C.Last_Id;
         In_Use := Id = C.Request_Id
           or else (for some I in C.Pending'Range => C.Pending (I) = Id);
         exit when not In_Use;
      end loop;
   end New_Id;

   procedure Connect
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Client_Id : String; Config : Connect_Settings;
      Now : Keel.Time.Time; Stat : out Net_Status;
      Username : String := ""; Password : Byte_Array := No_Password)
   is
      Length : Natural;
      Result : Codec_Status;
   begin
      if C.State not in Disconnected | Failed then
         Stat := In_Use;
         return;
      elsif not Config.Clean_Start then
         Stat := Not_Supported;
         return;
      elsif not Stream.Is_Open then
         Stat := Not_Connected;
         return;
      end if;
      --  A fresh session: nothing kept from before
      C.Held := False;
      C.Rx_Length := 0;
      C.Held_Size := 0;
      C.Tx_Length := 0;
      C.Pending := [others => 0];
      C.Request := Idle;
      C.Request_Id := 0;
      C.Code := 0;
      C.Reason := 0;
      C.S_Receive_Max := 65_535;
      C.S_Max_QoS := 2;
      C.S_Max_Packet := 0;
      C.S_Retain_OK := True;
      C.S_Disconnect := False;
      if C.Version = V_5 then
         V5.Build_Connect
           (C.Tx, Client_Id, Interfaces.Unsigned_16 (Config.Keep_Alive_S),
            Username, Password, Session_Expiry => 0,
            Receive_Max => 65_535, Max_Packet => C.Rx_Size,
            Length => Length, Stat => Result);
      else
         Build_Connect (C.Tx, Client_Id, Interfaces.Unsigned_16
                        (Config.Keep_Alive_S), Username, Password,
                        Length, Result);
      end if;
      Queued (C, Length, Result, Stat);
      if Stat /= Ok then
         return;
      end if;
      C.Keep_Alive :=
        Keel.Time.Time_Span (Config.Keep_Alive_S) * 1_000_000;
      C.State := Connecting;
      C.Waiting := True;
      C.Wait_Start := Now;
      C.Last_Sent := Now;
      Flush (C, Stream, Now, Stat);
      if Stat /= Ok then
         Fail (C, Stat, Stat);
      end if;
   end Connect;

   procedure Publish
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Topic : String; Payload : Byte_Array; Level : QoS; Retain : Boolean;
      Now : Keel.Time.Time; Stat : out Net_Status)
   is
      Id : Interfaces.Unsigned_16 := 0;
      Length : Natural;
      Result : Codec_Status;
      Slot : Pending_Size := 1;
   begin
      if C.State /= Connected then
         Stat := Not_Connected;
         return;
      end if;
      if Level = At_Least_Once then
         if not Free_Id (C) then
            Stat := Would_Block;
            return;
         end if;
         for I in C.Pending'Range loop
            if C.Pending (I) = 0 then
               Slot := I;
               exit;
            end if;
         end loop;
         New_Id (C, Id);
      end if;
      if C.Version = V_5 then
         V5.Build_Publish (C.Tx (C.Tx_Length + 1 .. C.Tx'Last), Topic,
                           Payload, Level, Retain, Id, Length, Result);
      else
         Build_Publish (C.Tx (C.Tx_Length + 1 .. C.Tx'Last), Topic, Payload,
                        Level, Retain, Id, Length, Result);
      end if;
      --  MQTT 5.0: the server's Maximum Packet Size [MQTT-3.1.2-24]
      if Result = Ok and then C.S_Max_Packet > 0
        and then Length > C.S_Max_Packet
      then
         Stat := No_Resources;
         return;
      end if;
      if Result = Ok and then Level = At_Least_Once and then C.S_Max_QoS = 0
      then
         Stat := Not_Supported;          --  [MQTT-3.2.2-11]
         return;
      end if;
      if Result = Ok and then Retain and then not C.S_Retain_OK then
         Stat := Not_Supported;
         return;
      end if;
      Queued (C, Length, Result, Stat);
      if Stat /= Ok then
         return;
      end if;
      if Level = At_Least_Once then
         C.Pending (Slot) := Id;
      end if;
      Flush (C, Stream, Now, Stat);
      if Stat /= Ok then
         Fail (C, Stat, Stat);
      end if;
   end Publish;

   procedure Request
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Filter : String; Level : QoS; Subscribing_Now : Boolean;
      Now : Keel.Time.Time; Stat : out Net_Status)
     with Pre  => Valid (C) and then Now <= Keel.Time.Max_Clock,
          Post => Valid (C)
   is
      Id : Interfaces.Unsigned_16;
      Length : Natural;
      Result : Codec_Status;
   begin
      if C.State /= Connected then
         Stat := Not_Connected;
         return;
      elsif C.Request in Subscribing | Unsubscribing then
         Stat := Would_Block;
         return;
      end if;
      C.Request_Id := 0;
      New_Id (C, Id);
      if C.Version = V_5 then
         if Subscribing_Now then
            V5.Build_Subscribe (C.Tx (C.Tx_Length + 1 .. C.Tx'Last), Id,
                                Filter, Level, Length, Result);
         else
            V5.Build_Unsubscribe (C.Tx (C.Tx_Length + 1 .. C.Tx'Last), Id,
                                  Filter, Length, Result);
         end if;
      elsif Subscribing_Now then
         Build_Subscribe (C.Tx (C.Tx_Length + 1 .. C.Tx'Last), Id, Filter,
                          Level, Length, Result);
      else
         Build_Unsubscribe (C.Tx (C.Tx_Length + 1 .. C.Tx'Last), Id, Filter,
                            Length, Result);
      end if;
      Queued (C, Length, Result, Stat);
      if Stat /= Ok then
         return;
      end if;
      C.Request := (if Subscribing_Now then Subscribing else Unsubscribing);
      C.Request_Id := Id;
      Flush (C, Stream, Now, Stat);
      if Stat /= Ok then
         Fail (C, Stat, Stat);
      end if;
   end Request;

   procedure Subscribe
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Filter : String; Level : QoS; Now : Keel.Time.Time;
      Stat : out Net_Status) is
   begin
      Request (C, Stream, Filter, Level, True, Now, Stat);
   end Subscribe;

   procedure Unsubscribe
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Filter : String; Now : Keel.Time.Time; Stat : out Net_Status) is
   begin
      Request (C, Stream, Filter, At_Most_Once, False, Now, Stat);
   end Unsubscribe;

   procedure Disconnect
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Now : Keel.Time.Time; Stat : out Net_Status)
   is
      Length : Natural;
      Result : Codec_Status;
   begin
      if C.State not in Connecting | Connected then
         Stat := Not_Connected;
         return;
      end if;
      Build_Empty (C.Tx (C.Tx_Length + 1 .. C.Tx'Last), Disconnect_Packet,
                   Length, Result);
      Queued (C, Length, Result, Stat);
      if Stat /= Ok then
         return;
      end if;
      C.State := Disconnecting;
      C.Waiting := False;
      Flush (C, Stream, Now, Stat);
      if Stat /= Ok then
         Fail (C, Stat, Stat);
      elsif C.Tx_Length = 0 then
         C.State := Disconnected;
      end if;
   end Disconnect;

   --  One whole packet at the front of the receive buffer. Stop: leave
   --  it there and parse no further for now.
   procedure Handle
     (C : in out Client; Kind : Packet_Kind; Flags : Byte;
      Header, Size : Natural; Stat : out Net_Status; Stop : out Boolean)
     with Pre  => Valid (C) and then Header in 2 .. 5 and then Header <= Size
                  and then Size <= C.Rx_Length and then not C.Held
                  and then C.State in Connecting | Connected | Disconnecting,
          Post => Valid (C) and then (if not Stop then not C.Held
                     and then C.Rx_Length = C.Rx_Length'Old)
                  and then (if C.Held then Stop)
   is
      Packet : constant Byte_Array := C.Rx (1 .. Size);
      Present : Boolean;
      Code : Byte;
      Id : Interfaces.Unsigned_16;
      Result : Codec_Status;
      Level : QoS;
      Retain, Dup : Boolean;
      TF, TL, PF, PL : Natural;
      Length : Natural;
      Reason : Byte;
      Props  : V5.Property_Summary;
   begin
      Stat := Ok;
      Stop := False;
      if C.State = Connecting and then C.Version = V_5 then
         --  The first packet from the server is CONNACK
         if Kind /= Connack then
            Fail (C, Protocol_Error, Stat);
            Stop := True;
            return;
         end if;
         V5.Parse_Connack (Packet, Header, Present, Reason, Props, Result);
         C.Code := Reason;
         C.Reason := Reason;
         if Result /= Ok or else Present then
            Fail (C, Protocol_Error, Stat);
         elsif Reason /= 0 then
            Fail (C, Connection_Refused, Stat);
         else
            C.S_Receive_Max := Props.Receive_Maximum;
            C.S_Max_QoS := Props.Maximum_QoS;
            C.S_Max_Packet := Props.Maximum_Packet_Size;
            C.S_Retain_OK := Props.Retain_Available;
            C.State := Connected;
            C.Waiting := False;
            return;
         end if;
         Stop := True;
         return;
      end if;
      if C.State = Connecting then
         --  The first packet from the server is CONNACK [MQTT-3.2.0-1]
         if Kind /= Connack then
            Fail (C, Protocol_Error, Stat);
            Stop := True;
            return;
         end if;
         Parse_Connack (Packet, Header, Present, Code, Result);
         C.Code := Code;
         --  A clean session has no session present [MQTT-3.2.2-1]
         if Result /= Ok or else Present then
            Fail (C, Protocol_Error, Stat);
         elsif Code /= 0 then
            Fail (C, Connection_Refused, Stat);
         else
            C.State := Connected;
            C.Waiting := False;
            return;
         end if;
         Stop := True;
         return;
      end if;

      case Kind is
         when Publish_Packet =>
            if C.Version = V_5 then
               V5.Parse_Publish (Packet, Header, Flags, Level, Retain, Dup,
                                 Id, TF, TL, PF, PL, Props, Result);
            else
               Parse_Publish (Packet, Header, Flags, Level, Retain, Dup, Id,
                              TF, TL, PF, PL, Result);
            end if;
            if Result /= Ok then
               Fail (C, Protocol_Error, Stat);
               Stop := True;
               return;
            end if;
            if Level = At_Least_Once then
               --  Acknowledge on taking ownership [MQTT-4.3.2-2]
               Build_Puback (C.Tx (C.Tx_Length + 1 .. C.Tx'Last), Id,
                             Length, Result);
               if Result /= Ok then
                  Stop := True;              --  no room: try again
                  return;
               end if;
               C.Tx_Length := C.Tx_Length + Length;
            end if;
            C.Held := True;
            C.Held_Size := Size;
            C.Topic_First := TF;
            C.Topic_Length := TL;
            C.Payload_First := PF;
            C.Payload_Length := PL;
            C.Msg_Level := Level;
            C.Msg_Retain := Retain;
            C.Msg_Dup := Dup;
            Stop := True;

         when Puback =>
            if C.Version = V_5 then
               V5.Parse_Puback (Packet, Header, Id, Reason, Props, Result);
               C.Reason := Reason;
            else
               Parse_Ack (Packet, Header, Id, Result);
            end if;
            if Result /= Ok then
               Fail (C, Protocol_Error, Stat);
               Stop := True;
               return;
            end if;
            for I in C.Pending'Range loop
               if C.Pending (I) = Id then
                  C.Pending (I) := 0;
               end if;
            end loop;

         when Suback =>
            if C.Version = V_5 then
               V5.Parse_Suback (Packet, Header, Id, Code, Props, Result);
               C.Reason := Code;
               if Code > 2 then
                  Code := 16#80#;          --  any failure reason
               end if;
            else
               Parse_Suback (Packet, Header, Id, Code, Result);
            end if;
            if Result /= Ok then
               Fail (C, Protocol_Error, Stat);
               Stop := True;
               return;
            end if;
            if C.Request = Subscribing and then Id = C.Request_Id then
               C.Request := (case Code is
                               when 0 => Granted_At_Most_Once,
                               when 1 => Granted_At_Least_Once,
                               --  more than asked for [MQTT-3.9.3-2]
                               when others => Refused);
               C.Request_Id := 0;
            end if;

         when Unsuback =>
            if C.Version = V_5 then
               V5.Parse_Unsuback (Packet, Header, Id, Reason, Props, Result);
               C.Reason := Reason;
            else
               Parse_Ack (Packet, Header, Id, Result);
            end if;
            if Result /= Ok then
               Fail (C, Protocol_Error, Stat);
               Stop := True;
               return;
            end if;
            if C.Request = Unsubscribing and then Id = C.Request_Id then
               C.Request := Idle;
               C.Request_Id := 0;
            end if;

         when Pingresp =>
            if Size /= Header then
               Fail (C, Protocol_Error, Stat);
               Stop := True;
               return;
            end if;
            C.Waiting := False;

         when Disconnect_Packet =>
            --  MQTT 5.0: the server may send DISCONNECT (section 3.14)
            if C.Version /= V_5 then
               Fail (C, Protocol_Error, Stat);
               Stop := True;
               return;
            end if;
            V5.Parse_Disconnect (Packet, Header, Reason, Props, Result);
            if Result /= Ok then
               Fail (C, Protocol_Error, Stat);
            else
               C.Reason := Reason;
               C.S_Disconnect := True;
               Fail (C, Connection_Closed, Stat);
            end if;
            Stop := True;

         when others =>
            --  CONNACK again, QoS 2 flow, or a client-only packet
            Fail (C, Protocol_Error, Stat);
            Stop := True;
      end case;
   end Handle;

   procedure Step
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Now : Keel.Time.Time; Stat : out Net_Status)
   is
      Got : Natural;
      Kind : Packet_Kind;
      Flags : Byte;
      Remaining, Header : Natural;
      Result : Codec_Status;
      Stop : Boolean;
      Length : Natural;
   begin
      if C.State in Disconnected | Failed then
         Stat := Not_Connected;
         return;
      end if;
      Flush (C, Stream, Now, Stat);
      if Stat /= Ok then
         Fail (C, Stat, Stat);
         return;
      end if;
      if C.State = Disconnecting then
         if C.Tx_Length = 0 then
            C.State := Disconnected;
         end if;
         return;
      end if;

      if C.Rx_Length < C.Rx_Size then
         Stream.Read (C.Rx (C.Rx_Length + 1 .. C.Rx'Last), Got, Stat);
         if Stat = Ok then
            C.Rx_Length := C.Rx_Length + Got;
         elsif Stat /= Would_Block then
            Fail (C, Stat, Stat);
            return;
         end if;
      end if;

      while not C.Held and then C.State in Connecting | Connected loop
         pragma Loop_Invariant (Valid (C));
         pragma Loop_Variant (Decreases => C.Rx_Length);
         Parse_Header (C.Rx (1 .. C.Rx_Length), Kind, Flags,
                       Remaining, Header, Result);
         if Result = Incomplete then
            if C.Rx_Length = C.Rx_Size then
               Fail (C, No_Resources, Stat);
               return;
            end if;
            exit;
         elsif Result /= Ok then
            Fail (C, Protocol_Error, Stat);
            return;
         elsif Remaining > C.Rx_Size - Header then
            Fail (C, No_Resources, Stat);
            return;
         end if;
         exit when Header + Remaining > C.Rx_Length;
         Handle (C, Kind, Flags, Header, Header + Remaining, Stat, Stop);
         if C.State = Failed then
            return;
         end if;
         exit when Stop;
         Drop (C, Header + Remaining);
      end loop;

      --  Timers: CONNACK and PINGRESP, then keep-alive (3.1.2.10)
      if C.Keep_Alive > 0 then
         if C.Waiting then
            if Now >= C.Wait_Start
              and then Now - C.Wait_Start >= C.Keep_Alive
            then
               Fail (C, Timeout, Stat);
               return;
            end if;
         elsif C.State = Connected and then Now >= C.Last_Sent
           and then Now - C.Last_Sent >= C.Keep_Alive
         then
            Build_Empty (C.Tx (C.Tx_Length + 1 .. C.Tx'Last), Pingreq,
                         Length, Result);
            if Result = Ok then
               C.Tx_Length := C.Tx_Length + Length;
               C.Waiting := True;
               C.Wait_Start := Now;
            end if;
         end if;
      end if;
      Flush (C, Stream, Now, Stat);
      if Stat /= Ok then
         Fail (C, Stat, Stat);
      end if;
   end Step;
end Keel.Net.MQTT;
