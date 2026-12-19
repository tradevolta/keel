--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.MQTT.Codec and Keel.Net.MQTT against MQTT 3.1.1: packet
--  bytes, the Remaining Length table (Table 2.4), the rules a server's
--  packets must keep, the client's states, acknowledgements and
--  keep-alive on an in-memory stream, a run over Keel.Net.Fake, and
--  random packets (a small fuzz run with every contract checked).
with Ada.Numerics.Discrete_Random;
with Interfaces;            use Interfaces;
with Keel.Time;
with Keel.Net;              use Keel.Net;
with Keel.Net.MQTT;         use Keel.Net.MQTT;
with Keel.Net.MQTT.Codec;   use Keel.Net.MQTT.Codec;
with Keel.Net.TCP_Streams;
with Keel.Net.Fake;
with Keel.Net.Backend;
with Pipes;                 use Pipes;
with Checks;                use Checks;

package body Mqtt_Tests is

   function Bytes (S : String) return Byte_Array is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for I in S'Range loop
         R (I - S'First) := Character'Pos (S (I));
      end loop;
      return R;
   end Bytes;

   Second : constant := 1_000_000;    --  Keel.Time counts microseconds

   procedure Header_Case
     (Name : String; Input : Byte_Array; Want : Codec_Status;
      Want_Remaining : Natural := 0)
   is
      Kind : Packet_Kind;
      Flags : Byte;
      Remaining, Header : Natural;
      St : Codec_Status;
   begin
      Parse_Header (Input, Kind, Flags, Remaining, Header, St);
      Check ("mqtt header: " & Name, St = Want
             and then (St /= Ok or else Remaining = Want_Remaining));
   end Header_Case;

   procedure Codec_Cases is
      Out_Buf : Byte_Array (0 .. 299);
      Length : Natural;
      St : Codec_Status;
      Kind : Packet_Kind;
      Flags : Byte;
      Remaining, Header : Natural;
      Level : QoS;
      Retain, Dup : Boolean;
      Id : Unsigned_16;
      TF, TL, PF, PL : Natural;
      Present : Boolean;
      Code : Byte;
   begin
      --  Table 2.4, at each edge
      Header_Case ("0", [16#C0#, 0], Ok, 0);
      Header_Case ("127", [16#30#, 16#7F#], Ok, 127);
      Header_Case ("128", [16#30#, 16#80#, 1], Ok, 128);
      Header_Case ("16383", [16#30#, 16#FF#, 16#7F#], Ok, 16_383);
      Header_Case ("16384", [16#30#, 16#80#, 16#80#, 1], Ok, 16_384);
      Header_Case ("2097151", [16#30#, 16#FF#, 16#FF#, 16#7F#], Ok,
                   2_097_151);
      Header_Case ("2097152", [16#30#, 16#80#, 16#80#, 16#80#, 1], Ok,
                   2_097_152);
      Header_Case ("268435455", [16#30#, 16#FF#, 16#FF#, 16#FF#, 16#7F#],
                   Ok, 268_435_455);
      Header_Case ("a fifth length byte",
                   [16#30#, 16#FF#, 16#FF#, 16#FF#, 16#FF#, 1], Malformed);
      Header_Case ("not the shortest form", [16#30#, 16#80#, 0], Malformed);
      Header_Case ("cut in the length", [16#30#, 16#80#], Incomplete);
      Header_Case ("one byte", [16#30#], Incomplete);
      Header_Case ("PUBREL flags 0010", [16#62#, 2, 0, 1], Ok, 2);
      Header_Case ("PUBREL flags 0000", [16#60#, 2, 0, 1], Malformed);
      Header_Case ("PUBACK flags 0001", [16#41#, 2, 0, 1], Malformed);
      Header_Case ("kind 0", [16#00#, 0], Malformed);
      Header_Case ("kind 15", [16#F0#, 0], Malformed);

      --  CONNECT, section 3.1, for client "keel", keep-alive 60
      Build_Connect (Out_Buf, "keel", 60, "", [1 .. 0 => 0], Length, St);
      Check ("mqtt build: CONNECT", St = Ok and then Length = 18
             and then Out_Buf (0 .. 17) =
               [16#10#, 16, 0, 4] & Bytes ("MQTT") & [4, 2, 0, 60, 0, 4]
               & Bytes ("keel"));
      Build_Connect (Out_Buf, "k", 0, "user", Bytes ("pw"), Length, St);
      Check ("mqtt build: CONNECT with user name and password",
             St = Ok and then Out_Buf (9) = 16#C2#
             and then Out_Buf (Length - 4 .. Length - 1) =
               [0, 2] & Bytes ("pw"));
      Build_Connect (Out_Buf, "k", 0, "", Bytes ("pw"), Length, St);
      Check ("mqtt build: a password without a user name is Invalid",
             St = Invalid and then Length = 0);
      Build_Connect (Out_Buf (0 .. 9), "keel", 60, "", [1 .. 0 => 0],
                     Length, St);
      Check ("mqtt build: CONNECT that does not fit is No_Room",
             St = No_Room and then Length = 0);

      Build_Publish (Out_Buf, "t/1", Bytes ("21.5"), At_Most_Once, False,
                     0, Length, St);
      Check ("mqtt build: PUBLISH QoS 0", St = Ok and then Length = 11
             and then Out_Buf (0 .. 10) =
               [16#30#, 9, 0, 3] & Bytes ("t/1") & Bytes ("21.5"));
      Build_Publish (Out_Buf, "t/1", Bytes ("x"), At_Least_Once, True,
                     16#1234#, Length, St);
      Check ("mqtt build: PUBLISH QoS 1, retained", St = Ok
             and then Out_Buf (0 .. Length - 1) =
               [16#33#, 8, 0, 3] & Bytes ("t/1") & [16#12#, 16#34#]
               & Bytes ("x"));
      Build_Publish (Out_Buf, "t/1", Bytes ("x"), At_Least_Once, False,
                     0, Length, St);
      Check ("mqtt build: QoS 1 with identifier 0 is Invalid",
             St = Invalid);
      Build_Publish (Out_Buf, "t/+", Bytes ("x"), At_Most_Once, False,
                     0, Length, St);
      Check ("mqtt build: a wildcard in a topic name is Invalid",
             St = Invalid);
      Build_Subscribe (Out_Buf, 10, "t/#", At_Least_Once, Length, St);
      Check ("mqtt build: SUBSCRIBE", St = Ok
             and then Out_Buf (0 .. Length - 1) =
               [16#82#, 8, 0, 10, 0, 3] & Bytes ("t/#") & [1]);
      Build_Unsubscribe (Out_Buf, 11, "t/#", Length, St);
      Check ("mqtt build: UNSUBSCRIBE", St = Ok
             and then Out_Buf (0 .. Length - 1) =
               [16#A2#, 7, 0, 11, 0, 3] & Bytes ("t/#"));
      Build_Empty (Out_Buf, Pingreq, Length, St);
      Check ("mqtt build: PINGREQ", St = Ok
             and then Out_Buf (0 .. 1) = [16#C0#, 0]);
      Build_Empty (Out_Buf, Disconnect_Packet, Length, St);
      Check ("mqtt build: DISCONNECT", St = Ok
             and then Out_Buf (0 .. 1) = [16#E0#, 0]);
      Build_Puback (Out_Buf, 7, Length, St);
      Check ("mqtt build: PUBACK", St = Ok
             and then Out_Buf (0 .. 3) = [16#40#, 2, 0, 7]);

      Check ("mqtt: topic filters (section 4.7.1)",
             Valid_Topic_Filter ("sport/tennis/player1/#")
             and then Valid_Topic_Filter ("sport/#")
             and then Valid_Topic_Filter ("#")
             and then Valid_Topic_Filter ("+")
             and then Valid_Topic_Filter ("+/tennis/#")
             and then Valid_Topic_Filter ("sport/+/player1")
             and then not Valid_Topic_Filter ("sport/tennis#")
             and then not Valid_Topic_Filter ("sport/tennis/#/ranking")
             and then not Valid_Topic_Filter ("sport+")
             and then not Valid_Topic_Filter (""));
      Check ("mqtt: topic names", Valid_Topic_Name ("sport/tennis")
             and then Valid_Topic_Name ("/")
             and then not Valid_Topic_Name ("sport/#")
             and then not Valid_Topic_Name ("")
             and then not Valid_Topic_Name ("a" & Character'Val (0)));

      --  Round trip: build, then parse what was built
      Build_Publish (Out_Buf, "keel/temp", Bytes ("21.5"), At_Least_Once,
                     True, 99, Length, St);
      Parse_Header (Out_Buf (0 .. Length - 1), Kind, Flags, Remaining,
                    Header, St);
      Parse_Publish (Out_Buf (0 .. Length - 1), Header, Flags, Level,
                     Retain, Dup, Id, TF, TL, PF, PL, St);
      Check ("mqtt: PUBLISH round trip", St = Ok and then Kind = Publish_Packet
             and then Level = At_Least_Once and then Retain and then not Dup
             and then Id = 99
             and then Out_Buf (TF .. TF + TL - 1) = Bytes ("keel/temp")
             and then Out_Buf (PF .. PF + PL - 1) = Bytes ("21.5"));
      declare
         procedure Publish_Case (Name : String; P : Byte_Array;
                                 Want : Codec_Status) is
         begin
            Parse_Header (P, Kind, Flags, Remaining, Header, St);
            if St = Ok then
               Parse_Publish (P, Header, Flags, Level, Retain, Dup, Id,
                              TF, TL, PF, PL, St);
            end if;
            Check ("mqtt parse: " & Name, St = Want);
         end Publish_Case;
      begin
         Publish_Case ("both QoS bits [MQTT-3.3.1-4]",
                       [16#36#, 5, 0, 1, 16#61#, 0, 1], Malformed);
         Publish_Case ("QoS 2 is Unsupported",
                       [16#34#, 5, 0, 1, 16#61#, 0, 1], Unsupported);
         Publish_Case ("DUP with QoS 0 [MQTT-3.3.1-2]",
                       [16#38#, 3, 0, 1, 16#61#], Malformed);
         Publish_Case ("a wildcard in the topic [MQTT-3.3.2-2]",
                       [16#30#, 3, 0, 1, 16#23#], Malformed);
         Publish_Case ("an empty topic", [16#30#, 2, 0, 0], Malformed);
         Publish_Case ("identifier 0 [MQTT-2.3.1-1]",
                       [16#32#, 5, 0, 1, 16#61#, 0, 0], Malformed);
         Publish_Case ("a topic past the end", [16#30#, 3, 0, 9, 16#61#],
                       Malformed);
         Publish_Case ("bad UTF-8 in the topic", [16#30#, 3, 0, 1, 16#FF#],
                       Malformed);
         Publish_Case ("an empty payload", [16#30#, 3, 0, 1, 16#61#], Ok);
      end;
      Parse_Connack ([16#20#, 2, 0, 0], 2, Present, Code, St);
      Check ("mqtt parse: CONNACK accepted", St = Ok and then Code = 0
             and then not Present);
      Parse_Connack ([16#20#, 2, 2, 0], 2, Present, Code, St);
      Check ("mqtt parse: CONNACK reserved bits [MQTT-3.2.2-1]",
             St = Malformed);
      Parse_Suback ([16#90#, 3, 0, 5, 16#80#], 2, Id, Code, St);
      Check ("mqtt parse: SUBACK failure", St = Ok and then Code = 16#80#
             and then Id = 5);
      Parse_Suback ([16#90#, 3, 0, 5, 3], 2, Id, Code, St);
      Check ("mqtt parse: SUBACK code 3 is Malformed", St = Malformed);
   end Codec_Cases;

   ----------------------------------------------------------------

   P : Pipe;

   procedure Connected
     (C : in out Client; Keep_Alive : Natural := 60)
   is
      St : Net_Status;
      Dropped : Byte_Array := Take (P);
      pragma Unreferenced (Dropped);
   begin
      P.In_Length := 0;
      P.Read_Limit := Natural'Last;
      P.Write_Limit := Natural'Last;
      P.Open := True;
      Connect (C, P, "keel", (Keep_Alive_S => Keep_Alive, others => <>),
               0, St);
      Feed (P, [16#20#, 2, 0, 0]);
      Step (C, P, 0, St);
      declare
         Sent : constant Byte_Array := Take (P);
         pragma Unreferenced (Sent);
      begin
         null;
      end;
   end Connected;

   procedure Client_Cases is
      C : Client (V_3_1_1, 256, 256, 2);
      St : Net_Status;
      TF, TL, PF, PL : Natural;
      Found : Boolean;
   begin
      Connect (C, P, "keel", (others => <>), 0, St);
      Check ("client: CONNECT sent, Connecting", St = Ok
             and then State_Of (C) = Connecting
             and then Take (P) = [16#10#, 16, 0, 4] & Bytes ("MQTT")
                                 & [4, 2, 0, 60, 0, 4] & Bytes ("keel"));
      Publish (C, P, "t", Bytes ("x"), At_Most_Once, False, 0, St);
      Check ("client: no PUBLISH before CONNACK", St = Not_Connected);
      P.Read_Limit := 1;                   --  the CONNACK a byte a time
      Feed (P, [16#20#, 2, 0, 0]);
      for K in 1 .. 3 loop
         Step (C, P, 0, St);
      end loop;
      Check ("client: not yet, three bytes of four",
             St = Ok and then State_Of (C) = Connecting);
      Step (C, P, 0, St);
      Check ("client: Connected", St = Ok and then State_Of (C) = Connected);
      P.Read_Limit := Natural'Last;

      Publish (C, P, "t/1", Bytes ("21.5"), At_Most_Once, False, 0, St);
      Check ("client: PUBLISH QoS 0", St = Ok and then Take (P) =
             [16#30#, 9, 0, 3] & Bytes ("t/1") & Bytes ("21.5"));
      Publish (C, P, "t/1", Bytes ("a"), At_Least_Once, False, 0, St);
      Check ("client: PUBLISH QoS 1, identifier 1", St = Ok
             and then Pending_Of (C) = 1 and then Take (P) =
               [16#32#, 8, 0, 3] & Bytes ("t/1") & [0, 1] & Bytes ("a"));
      Publish (C, P, "t/1", Bytes ("b"), At_Least_Once, False, 0, St);
      Publish (C, P, "t/1", Bytes ("c"), At_Least_Once, False, 0, St);
      Check ("client: Max_Pending unacknowledged is Would_Block",
             St = Would_Block and then Pending_Of (C) = 2);
      Feed (P, [16#40#, 2, 0, 1, 16#40#, 2, 0, 2]);
      Step (C, P, 0, St);
      Check ("client: PUBACKs clear them", St = Ok and then Pending_Of (C) = 0);
      declare
         Dropped : constant Byte_Array := Take (P);
         pragma Unreferenced (Dropped);
      begin
         null;
      end;
      Publish (C, P, "t/+", Bytes ("x"), At_Most_Once, False, 0, St);
      Check ("client: a wildcard topic is Invalid_Config",
             St = Invalid_Config);
      Publish (C, P, "t", [0 .. 299 => 0], At_Most_Once, False, 0, St);
      Check ("client: larger than Tx_Size is No_Resources",
             St = No_Resources);

      Subscribe (C, P, "t/#", At_Least_Once, 0, St);
      Check ("client: SUBSCRIBE", St = Ok and then Request_Of (C) = Subscribing
             and then Take (P) =
               [16#82#, 8, 0, 3, 0, 3] & Bytes ("t/#") & [1]);
      Subscribe (C, P, "u/#", At_Least_Once, 0, St);
      Check ("client: one request at a time", St = Would_Block);
      Feed (P, [16#90#, 3, 0, 3, 1]);
      Step (C, P, 0, St);
      Check ("client: SUBACK granted QoS 1",
             Request_Of (C) = Granted_At_Least_Once);

      Feed (P, [16#32#, 10, 0, 3] & Bytes ("t/2") & [0, 7] & Bytes ("hi!")
            & [16#30#, 5, 0, 1] & Bytes ("u") & Bytes ("ok"));
      Step (C, P, 0, St);
      Next (C, TF, TL, PF, PL, Found);
      Check ("client: a QoS 1 message, acknowledged",
             Found and then Text_Of (C, TF, TL) = "t/2"
             and then Text_Of (C, PF, PL) = "hi!"
             and then Level_Of (C) = At_Least_Once
             and then Take (P) = [16#40#, 2, 0, 7]);
      Step (C, P, 0, St);
      Next (C, TF, TL, PF, PL, Found);
      Check ("client: held until Release", Found
             and then Text_Of (C, TF, TL) = "t/2");
      Release (C);
      Step (C, P, 0, St);
      Next (C, TF, TL, PF, PL, Found);
      Check ("client: then the next", Found
             and then Text_Of (C, TF, TL) = "u"
             and then Data_Of (C, PF, PL) = Bytes ("ok")
             and then Level_Of (C) = At_Most_Once);
      Release (C);
      Next (C, TF, TL, PF, PL, Found);
      Check ("client: none left", not Found);

      P.Write_Limit := 3;                   --  a slow stream
      Publish (C, P, "t/1", Bytes ("21.5"), At_Most_Once, False, 0, St);
      for K in 1 .. 4 loop
         Step (C, P, 0, St);
      end loop;
      Check ("client: partial writes deliver it whole", St = Ok
             and then Take (P) =
               [16#30#, 9, 0, 3] & Bytes ("t/1") & Bytes ("21.5"));
      P.Write_Limit := Natural'Last;

      Unsubscribe (C, P, "t/#", 0, St);
      Feed (P, [16#B0#, 2] & [0, 4]);
      Step (C, P, 0, St);
      Check ("client: UNSUBACK", Request_Of (C) = Idle
             and then Take (P) = [16#A2#, 7, 0, 4, 0, 3] & Bytes ("t/#"));

      Disconnect (C, P, 0, St);
      Check ("client: DISCONNECT", St = Ok
             and then State_Of (C) = Disconnected
             and then Take (P) = [16#E0#, 0]);
      Step (C, P, 0, St);
      Check ("client: Step when Disconnected is Not_Connected",
             St = Not_Connected);
   end Client_Cases;

   procedure Keep_Alive_Cases is
      C : Client (V_3_1_1, 64, 64, 1);
      St : Net_Status;
   begin
      Connected (C, Keep_Alive => 1);
      Step (C, P, 999_999, St);
      Check ("keep-alive: nothing before the interval", Take (P)'Length = 0);
      Step (C, P, Second, St);
      Check ("keep-alive: PINGREQ after it", Take (P) = [16#C0#, 0]);
      Feed (P, [16#D0#, 0]);
      Step (C, P, 1_000_010, St);
      Step (C, P, 2_000_000, St);
      Check ("keep-alive: PINGRESP answered it; the next ping",
             State_Of (C) = Connected and then Take (P) = [16#C0#, 0]);
      Step (C, P, 3_000_000, St);
      Check ("keep-alive: no PINGRESP is Timeout",
             St = Timeout and then State_Of (C) = Failed);
      declare
         D : Client (V_3_1_1, 64, 64, 1);
      begin
         Connect (D, P, "keel", (Keep_Alive_S => 1, others => <>), 0, St);
         Step (D, P, Second, St);
         Check ("keep-alive: no CONNACK is Timeout", St = Timeout);
      end;
   end Keep_Alive_Cases;

   procedure Failure_Cases is
      St : Net_Status;
   begin
      declare
         C : Client (V_3_1_1, 64, 64, 1);
      begin
         Connect (C, P, "keel", (others => <>), 0, St);
         Feed (P, [16#20#, 2, 0, 5]);
         Step (C, P, 0, St);
         Check ("client: refused, code 5", St = Connection_Refused
                and then Return_Code_Of (C) = 5
                and then State_Of (C) = Failed);
      end;
      declare
         C : Client (V_3_1_1, 64, 64, 1);
      begin
         Connect (C, P, "keel", (others => <>), 0, St);
         Feed (P, [16#30#, 3, 0, 1] & Bytes ("a"));
         Step (C, P, 0, St);
         Check ("client: PUBLISH before CONNACK is Protocol_Error",
                St = Protocol_Error and then State_Of (C) = Failed);
      end;
      declare
         C : Client (V_3_1_1, 64, 64, 1);
      begin
         Connected (C);
         Feed (P, [16#36#, 5, 0, 1, 16#61#, 0, 1]);
         Step (C, P, 0, St);
         Check ("client: QoS 3 closes [MQTT-3.3.1-4]", St = Protocol_Error);
      end;
      declare
         C : Client (V_3_1_1, 64, 64, 1);
      begin
         Connected (C);
         Feed (P, [16#30#, 100]);
         Step (C, P, 0, St);
         Check ("client: a packet over Rx_Size is No_Resources",
                St = No_Resources and then State_Of (C) = Failed);
      end;
      declare
         C : Client (V_3_1_1, 64, 64, 1);
      begin
         Connected (C);
         Feed (P, [16#10#, 0]);
         Step (C, P, 0, St);
         Check ("client: a CONNECT from the server is Protocol_Error",
                St = Protocol_Error);
         Connected (C);
         Check ("client: Connect again after Failed",
                State_Of (C) = Connected);
         P.Open := False;
         Step (C, P, 0, St);
         Check ("client: the stream closing fails it",
                St = Connection_Closed and then State_Of (C) = Failed);
         P.Open := True;
      end;
      declare
         C5 : Client (V_5, 64, 64, 1);
         C : Client (V_3_1_1, 64, 64, 1);
      begin
         Connect (C5, P, "keel", (others => <>), 0, St);
         Check ("client: MQTT 5 CONNECT is sent",
                St = Ok and then State_Of (C5) = Connecting);
         Connect (C, P, "keel", (Clean_Start => False, others => <>), 0, St);
         Check ("client: a saved session is Not_Supported in phase 1",
                St = Not_Supported);
      end;
   end Failure_Cases;

   --  The client over a TCP_Stream on the fake network
   Rx, Tx : aliased Byte_Array := [0 .. 511 => 0];
   Net : aliased Keel.Net.Fake.Network;

   procedure Over_Fake is
      use Keel.Net.TCP_Streams;
      S : TCP_Stream (Net'Access);
      C : Client (V_3_1_1, 256, 256, 2);
      St : Net_Status;
      Buf : Byte_Array (0 .. 99);
      Got : Natural;
      Slot : Keel.Net.Backend.Valid_Slot;
      Me : constant Settings :=
        (Mode => Static, Address => [192, 168, 1, 20],
         Netmask => [255, 255, 255, 0], Gateway => [192, 168, 1, 1],
         DNS => [192, 168, 1, 1]);
   begin
      Net.Open (Me, St);
      Open (S, Rx'Access, Tx'Access, St);
      Connect (S, [192, 168, 1, 10], 1883, St);
      Net.Poll (0, St);
      Slot := Slot_Of (S);
      Connect (C, S, "keel-pico", (others => <>), 0, St);
      Net.Poll (0, St);
      Keel.Net.Fake.Peer_Take (Net, Slot, Buf, Got);
      Check ("fake: the broker gets CONNECT", Got = 23
             and then Buf (0) = 16#10#);
      Keel.Net.Fake.Peer_Send (Net, Slot, [16#20#, 2, 0, 0]);
      Net.Poll (0, St);
      Step (C, S, 0, St);
      Check ("fake: Connected", State_Of (C) = Connected);
      Publish (C, S, "keel/temp", Bytes ("21.5"), At_Least_Once, False,
               0, St);
      Net.Poll (0, St);
      Keel.Net.Fake.Peer_Take (Net, Slot, Buf, Got);
      Check ("fake: the broker gets PUBLISH QoS 1", Got = 19
             and then Buf (0) = 16#32#);
      Keel.Net.Fake.Peer_Send (Net, Slot, [16#40#, 2, 0, 1]);
      Net.Poll (0, St);
      Step (C, S, 0, St);
      Check ("fake: PUBACK", St = Ok and then Pending_Of (C) = 0);
   end Over_Fake;

   --  Random bytes from the server after CONNACK, and straight into the
   --  parsers: each run must end with a status, never an exception
   procedure Fuzz is
      package Random_Bytes is new Ada.Numerics.Discrete_Random (Byte);
      Gen : Random_Bytes.Generator;
      Runs : constant := 20_000;
      Ended : Natural := 0;
      St : Net_Status;
   begin
      Random_Bytes.Reset (Gen, 311);
      for Run in 1 .. Runs loop
         declare
            C : Client (V_3_1_1, 64, 64, 2);
            Input : Byte_Array (0 .. Natural (Random_Bytes.Random (Gen)) mod 48);
            Kind : Packet_Kind;
            Flags : Byte;
            Remaining, Header : Natural;
            CS : Codec_Status;
            Level : QoS;
            Retain, Dup : Boolean;
            Id : Unsigned_16;
            TF, TL, PF, PL : Natural;
         begin
            for B of Input loop
               B := Random_Bytes.Random (Gen);
            end loop;
            --  Mostly real kinds and short lengths
            Input (0) := (Input (0) mod 14 + 1) * 16 + Input (0) / 16 mod 4
                         * (if Input (0) mod 3 = 0 then 1 else 2);
            if Input'Length > 1 then
               Input (1) := Input (1) mod 50;
            end if;
            Connected (C);
            Feed (P, Input);
            for K in 1 .. 3 loop
               Step (C, P, Keel.Time.Time (K), St);
               Release (C);
            end loop;
            Parse_Header (Input, Kind, Flags, Remaining, Header, CS);
            if CS = Ok and then Kind = Publish_Packet then
               Parse_Publish (Input, Header, Flags, Level, Retain, Dup, Id,
                              TF, TL, PF, PL, CS);
            end if;
            Ended := Ended + 1;
         end;
      end loop;
      Check ("mqtt: 20000 random packets end with a status", Ended = Runs);
   end Fuzz;

   procedure Run is
   begin
      Codec_Cases;
      Client_Cases;
      Keep_Alive_Cases;
      Failure_Cases;
      Over_Fake;
      Fuzz;
   end Run;
end Mqtt_Tests;
