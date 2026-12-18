--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.MQTT (experimental): an MQTT 3.1.1 or MQTT 5.0 client at
--  QoS 0 and 1 (design section 4.4, decision 9), in SPARK and proved free of
--  run-time errors. It runs over any Keel.Net.Stream (decision 4): a
--  TCP_Stream now, a TLS stream in phase 2. It never blocks: each call
--  queues a packet in the client's send buffer and writes what the
--  stream takes, and Step reads, parses, acknowledges and pings.
--  Sections and rules are those of OASIS "MQTT Version 3.1.1".
with Interfaces;
with Keel.Time;
with Keel.Net.Stream; use Keel.Net.Stream;

package Keel.Net.MQTT
  with SPARK_Mode
is
   use type Keel.Time.Time;
   use type Keel.Time.Time_Span;

   type MQTT_Version is (V_3_1_1, V_5);

   --  MQTT 5.0 (OASIS MQTT Version 5.0, 2019), a client of Version V_5:
   --  * CONNECT at protocol level 5 with Clean Start and no will; it
   --    sends Maximum Packet Size = Rx_Size, so the server sends no
   --    larger packet, and nothing else: no Topic Alias Maximum (0),
   --    so no Topic Alias may arrive [MQTT-3.3.2-8].
   --  * Properties are parsed and checked on every packet received
   --    (CONNACK, PUBLISH, PUBACK, SUBACK, UNSUBACK, DISCONNECT): each
   --    well-formed, allowed in that packet, not repeated unless
   --    allowed, with bounded Variable Byte Integers in shortest form.
   --    Kept: CONNACK Receive Maximum, Maximum QoS, Maximum Packet
   --    Size, Server Keep Alive, Retain Available; the Reason String.
   --  * Reason codes of CONNACK, PUBACK, SUBACK, UNSUBACK and a server
   --    DISCONNECT are checked and kept (Reason_Code_Of).
   --  * PUBLISH carries an empty Property Length; a received one may
   --    carry properties, which are checked and skipped.
   --  * A server DISCONNECT ends the connection (Connection_Closed).
   --  * QoS 0 and 1 only (decision 9).
   --  Not supported: wills, AUTH and enhanced authentication, Topic
   --  Alias, Subscription Identifiers sent by the client, sending
   --  User Properties, Request/Response, saved sessions (Clean Start
   --  False), Flow control by Receive Maximum (one subscribe at a
   --  time, as in 3.1.1), Server Keep Alive replacing the client's
   --  (the client keeps its own), DISCONNECT with a reason.
   --  QoS 2 comes later, with saved sessions (decision 9)
   type QoS is (At_Most_Once, At_Least_Once);

   type Client_State is
     (Disconnected, Connecting, Connected, Disconnecting, Failed);

   --  The one subscribe or unsubscribe that may be outstanding
   type Request_State is
     (Idle, Subscribing, Unsubscribing,
      Granted_At_Most_Once, Granted_At_Least_Once, Refused);

   subtype Buffer_Size is Positive range 1 .. 2**24;
   subtype Pending_Size is Positive range 1 .. 1_024;

   --  Rx_Size: the largest packet accepted; Tx_Size: the send queue;
   --  Max_Pending: QoS 1 publishes awaiting PUBACK
   type Client
     (Version     : MQTT_Version;
      Rx_Size     : Buffer_Size;
      Tx_Size     : Buffer_Size;
      Max_Pending : Pending_Size)
   is limited private;

   type Connect_Settings is record
      --  Seconds; 0 turns keep-alive off (section 3.1.2.10)
      Keep_Alive_S : Natural range 0 .. 65_535 := 60;
      --  Phase 1 connects with a clean session; False is Not_Supported
      Clean_Start  : Boolean := True;
   end record;

   No_Password : constant Byte_Array (1 .. 0) := [others => 0];

   --  Send CONNECT on Stream, which must already be connected (a
   --  TCP_Stream after its Connect). State becomes Connecting, then
   --  Connected when Step reads the CONNACK. In_Use: not Disconnected
   --  or Failed. Not_Supported: Clean_Start False.
   --  (V_5 sends an MQTT 5.0 CONNECT.)
   --  Invalid_Config: a client identifier or user name that is not
   --  valid text, or a password without a user name. Not_Connected:
   --  the stream is not open. No_Resources: CONNECT is larger than
   --  Tx_Size.
   procedure Connect
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Client_Id : String; Config : Connect_Settings;
      Now : Keel.Time.Time; Stat : out Net_Status;
      Username : String := ""; Password : Byte_Array := No_Password)
     with Pre => Now <= Keel.Time.Max_Clock;

   --  Not_Connected: not Connected. Invalid_Config: not a valid topic
   --  name. No_Resources: larger than Tx_Size. Would_Block: no room in
   --  the send queue yet, or Max_Pending QoS 1 publishes unacknowledged.
   procedure Publish
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Topic : String; Payload : Byte_Array; Level : QoS; Retain : Boolean;
      Now : Keel.Time.Time; Stat : out Net_Status)
     with Pre => Now <= Keel.Time.Max_Clock;

   --  One filter at a time: Would_Block while one is outstanding.
   --  Request_Of shows the answer once Step reads the SUBACK.
   procedure Subscribe
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Filter : String; Level : QoS; Now : Keel.Time.Time;
      Stat : out Net_Status)
     with Pre => Now <= Keel.Time.Max_Clock;

   procedure Unsubscribe
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Filter : String; Now : Keel.Time.Time; Stat : out Net_Status)
     with Pre => Now <= Keel.Time.Max_Clock;

   --  Send DISCONNECT (section 3.14). Disconnected once it is written;
   --  Disconnecting until then. The caller closes the stream after.
   procedure Disconnect
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Now : Keel.Time.Time; Stat : out Net_Status)
     with Pre => Now <= Keel.Time.Max_Clock;

   --  Write what is queued, read what has come, handle every whole
   --  packet up to the next PUBLISH for the application, and ping when
   --  the keep-alive interval has passed with nothing sent. Ok or
   --  Would_Block: all is well. Otherwise the state is Failed:
   --  Connection_Refused (Return_Code_Of gives the CONNACK code),
   --  Protocol_Error (a packet the standard forbids), Timeout (no
   --  CONNACK or PINGRESP within the keep-alive interval),
   --  No_Resources (a packet larger than Rx_Size), or the stream's
   --  own error. Not_Connected: Disconnected or Failed.
   procedure Step
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Now : Keel.Time.Time; Stat : out Net_Status)
     with Pre => Now <= Keel.Time.Max_Clock;

   --  The PUBLISH Step stopped at, as places in the client's receive
   --  buffer (read them with Data_Of); valid until Release. Step
   --  reads no further packet until then. A QoS 1 message has been
   --  acknowledged already.
   procedure Next
     (C : Client; Topic_First, Topic_Last : out Natural;
      Payload_First, Payload_Last : out Natural; Found : out Boolean)
     with Post => (if Found then Topic_First in 1 .. Topic_Last
                     and then Topic_Last <= C.Rx_Size
                     and then Payload_First >= 1
                     and then Payload_First <= Payload_Last + 1
                     and then Payload_Last <= C.Rx_Size);
   procedure Release (C : in out Client);

   --  Bytes First .. Last of the receive buffer (indexed from 1)
   function Data_Of (C : Client; First, Last : Natural) return Byte_Array
     with Pre  => First >= 1 and then Last <= C.Rx_Size
                  and then First <= Last + 1,
          Post => Data_Of'Result'Length = Last + 1 - First;
   function Text_Of (C : Client; First, Last : Natural) return String
     with Pre  => First >= 1 and then Last <= C.Rx_Size
                  and then First <= Last + 1,
          Post => Text_Of'Result'Length = Last + 1 - First;

   function State_Of (C : Client) return Client_State;
   --  QoS 1 publishes awaiting PUBACK
   function Pending_Of (C : Client) return Natural
     with Post => Pending_Of'Result <= C.Max_Pending;
   function Request_Of (C : Client) return Request_State;
   --  The last CONNACK return code (section 3.2.2.3)
   function Return_Code_Of (C : Client) return Interfaces.Unsigned_8;
   --  The QoS 1 message Next shows was sent before (DUP)
   function Duplicate_Of (C : Client) return Boolean;
   function Retain_Of (C : Client) return Boolean;
   function Level_Of (C : Client) return QoS;

   --  MQTT 5.0 only (V_3_1_1: 0 and the defaults)
   --  The reason code of the last CONNACK, PUBACK, SUBACK, UNSUBACK or
   --  server DISCONNECT (MQTT 5.0 section 2.4)
   function Reason_Code_Of (C : Client) return Interfaces.Unsigned_8;
   --  From the CONNACK properties; defaults when absent
   function Server_Receive_Maximum_Of (C : Client) return Natural;
   function Server_Maximum_QoS_Of (C : Client) return Natural;
   function Server_Max_Packet_Size_Of (C : Client) return Natural;
   function Server_Retain_Available_Of (C : Client) return Boolean;
   --  A server DISCONNECT ended the connection
   function Server_Disconnected_Of (C : Client) return Boolean;

private
   type Id_Table is array (Pending_Size range <>) of Interfaces.Unsigned_16;

   type Client
     (Version     : MQTT_Version;
      Rx_Size     : Buffer_Size;
      Tx_Size     : Buffer_Size;
      Max_Pending : Pending_Size)
   is limited record
      State      : Client_State := Disconnected;
      Rx         : Byte_Array (1 .. Rx_Size) := [others => 0];
      Rx_Length  : Natural := 0;
      Held       : Boolean := False;
      Held_Size  : Natural := 0;
      Topic_First, Topic_Length     : Natural := 0;
      Payload_First, Payload_Length : Natural := 0;
      Msg_Level  : QoS := At_Most_Once;
      Msg_Retain : Boolean := False;
      Msg_Dup    : Boolean := False;
      Tx         : Byte_Array (1 .. Tx_Size) := [others => 0];
      Tx_Length  : Natural := 0;
      Pending    : Id_Table (1 .. Max_Pending) := [others => 0];
      Last_Id    : Interfaces.Unsigned_16 := 0;
      Request    : Request_State := Idle;
      Request_Id : Interfaces.Unsigned_16 := 0;
      Code       : Interfaces.Unsigned_8 := 0;
      Keep_Alive : Keel.Time.Time_Span := 0;
      Last_Sent  : Keel.Time.Time := 0;
      Waiting    : Boolean := False;  --  for CONNACK or PINGRESP
      Wait_Start : Keel.Time.Time := 0;
      --  MQTT 5.0
      Reason     : Interfaces.Unsigned_8 := 0;
      S_Receive_Max : Natural := 65_535;
      S_Max_QoS  : Natural := 2;
      S_Max_Packet : Natural := 0;
      S_Retain_OK : Boolean := True;
      S_Disconnect : Boolean := False;
   end record
     with Type_Invariant => Valid (Client);

   function Valid (C : Client) return Boolean is
     (C.Rx_Length <= C.Rx_Size and then C.Tx_Length <= C.Tx_Size
       and then C.Held_Size <= C.Rx_Length
       and then (if C.Held then C.Held_Size > 0
                   and then C.Topic_Length > 0
                   and then C.Topic_First >= 1
                   and then C.Topic_First - 1 <= C.Held_Size - C.Topic_Length
                   and then C.Payload_First >= 1
                   and then C.Payload_First - 1 <= C.Held_Size - C.Payload_Length)
       and then C.Keep_Alive >= 0
       and then C.Last_Sent <= Keel.Time.Max_Clock
       and then C.Wait_Start <= Keel.Time.Max_Clock);

   function State_Of (C : Client) return Client_State is (C.State);
   function Request_Of (C : Client) return Request_State is (C.Request);
   function Return_Code_Of (C : Client) return Interfaces.Unsigned_8 is
     (C.Code);
   function Duplicate_Of (C : Client) return Boolean is (C.Msg_Dup);
   function Retain_Of (C : Client) return Boolean is (C.Msg_Retain);
   function Level_Of (C : Client) return QoS is (C.Msg_Level);
   function Reason_Code_Of (C : Client) return Interfaces.Unsigned_8 is
     (C.Reason);
   function Server_Receive_Maximum_Of (C : Client) return Natural is
     (C.S_Receive_Max);
   function Server_Maximum_QoS_Of (C : Client) return Natural is
     (C.S_Max_QoS);
   function Server_Max_Packet_Size_Of (C : Client) return Natural is
     (C.S_Max_Packet);
   function Server_Retain_Available_Of (C : Client) return Boolean is
     (C.S_Retain_OK);
   function Server_Disconnected_Of (C : Client) return Boolean is
     (C.S_Disconnect);
end Keel.Net.MQTT;
