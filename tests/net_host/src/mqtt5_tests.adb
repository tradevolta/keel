--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.MQTT.V5 and a V_5 client: Variable Byte Integers,
--  properties, CONNECT/PUBLISH/SUBSCRIBE bytes, CONNACK reason
--  codes, and a session on an in-memory stream.
with Interfaces;           use Interfaces;
with Keel.Net;             use Keel.Net;
with Keel.Net.MQTT;        use Keel.Net.MQTT;
with Keel.Net.MQTT.Codec;
with Keel.Net.MQTT.V5;     use Keel.Net.MQTT.V5;
with Pipes;                use Pipes;
with Checks;               use Checks;

package body Mqtt5_Tests is

   package Codec renames Keel.Net.MQTT.Codec;
   use type Codec.Codec_Status;

   function Bytes (S : String) return Byte_Array is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for I in S'Range loop
         R (I - S'First) := Character'Pos (S (I));
      end loop;
      return R;
   end Bytes;

   procedure Codec_Cases is
      Value, Size : Natural;
      St : Keel.Net.MQTT.Codec.Codec_Status;
      Out_Buf : Byte_Array (0 .. 299);
      Length : Natural;
      Kind : Keel.Net.MQTT.Codec.Packet_Kind;
      Flags : Byte;
      Remaining, Header : Natural;
      Present : Boolean;
      Reason : Byte;
      Props : Property_Summary;
      Level : QoS;
      Retain, Dup : Boolean;
      Id : Unsigned_16;
      TF, TL, PF, PL : Natural;
   begin
      Parse_VBI ([0], 0, Value, Size, St);
      Check ("mqtt5 vbi: 0", St = Codec.Ok and then Value = 0 and then Size = 1);
      Parse_VBI ([127], 0, Value, Size, St);
      Check ("mqtt5 vbi: 127", St = Codec.Ok and then Value = 127);
      Parse_VBI ([16#80#, 1], 0, Value, Size, St);
      Check ("mqtt5 vbi: 128", St = Codec.Ok and then Value = 128
             and then Size = 2);
      Parse_VBI ([16#80#, 0], 0, Value, Size, St);
      Check ("mqtt5 vbi: not the shortest form", St = Codec.Malformed);
      Parse_VBI ([16#FF#, 16#FF#, 16#FF#, 16#7F#], 0, Value, Size, St);
      Check ("mqtt5 vbi: 268435455",
             St = Codec.Ok and then Value = Max_VBI and then Size = 4);
      Parse_VBI ([16#FF#, 16#FF#, 16#FF#, 16#FF#], 0, Value, Size, St);
      Check ("mqtt5 vbi: a fifth byte is Malformed", St = Codec.Malformed);

      Build_Connect (Out_Buf, "keel", 60, "", [1 .. 0 => 0],
                     Session_Expiry => 0, Receive_Max => 65_535,
                     Max_Packet => 256, Length => Length, Stat => St);
      Check ("mqtt5 build: CONNECT with Maximum Packet Size",
             St = Codec.Ok and then Out_Buf (0) = 16#10#
             and then Out_Buf (8) = 5
             and then Out_Buf (9) = 2);
      Build_Publish (Out_Buf, "t/1", Bytes ("21.5"), At_Most_Once, False,
                     0, Length, St);
      Check ("mqtt5 build: PUBLISH QoS 0 has Property Length 0",
             St = Codec.Ok
             and then Out_Buf (0 .. Length - 1) =
               [16#30#, 10, 0, 3] & Bytes ("t/1") & [0] & Bytes ("21.5"));
      Build_Subscribe (Out_Buf, 3, "t/#", At_Least_Once, Length, St);
      Check ("mqtt5 build: SUBSCRIBE",
             St = Codec.Ok
             and then Out_Buf (0 .. Length - 1) =
               [16#82#, 9, 0, 3, 0, 0, 3] & Bytes ("t/#") & [1]);

      --  CONNACK success, Session Present 0, reason 0, no properties
      Keel.Net.MQTT.Codec.Parse_Header
        ([16#20#, 3, 0, 0, 0], Kind, Flags, Remaining, Header, St);
      Parse_Connack ([16#20#, 3, 0, 0, 0], Header, Present, Reason, Props,
                     St);
      Check ("mqtt5 parse: CONNACK accepted",
             St = Codec.Ok and then not Present and then Reason = 0);

      Parse_Connack ([16#20#, 3, 0, 16#87#, 0], 2, Present, Reason, Props,
                     St);
      Check ("mqtt5 parse: CONNACK not authorized",
             St = Codec.Ok and then Reason = 16#87#);

      --  PUBLISH QoS 0 with empty properties
      declare
         Pkt : constant Byte_Array :=
           [16#30#, 9, 0, 3] & Bytes ("t/1") & [0] & Bytes ("hi");
      begin
         Keel.Net.MQTT.Codec.Parse_Header
           (Pkt, Kind, Flags, Remaining, Header, St);
         Parse_Publish (Pkt, Header, Flags, Level, Retain, Dup, Id,
                        TF, TL, PF, PL, Props, St);
         Check ("mqtt5 parse: PUBLISH",
                St = Codec.Ok and then Level = At_Most_Once
                and then TL = 3 and then PL = 2);
      end;

      Parse_Properties
        ([0], 0, 1, Keel.Net.MQTT.Codec.Connack, Props, St);
      Check ("mqtt5 parse: unknown property 0 is Malformed",
             St = Codec.Malformed);
   end Codec_Cases;

   P : Pipe;

   procedure Client_Cases is
      C : Client (V_5, 256, 256, 2);
      St : Net_Status;
      TF, TL, PF, PL : Natural;
      Found : Boolean;
   begin
      P.Open := True;
      P.In_Length := 0;
      P.Out_Length := 0;
      P.Read_Limit := Natural'Last;
      P.Write_Limit := Natural'Last;

      Connect (C, P, "keel", (Keep_Alive_S => 60, others => <>), 0, St);
      Check ("mqtt5 client: CONNECT, Connecting",
             St = Ok and then State_Of (C) = Connecting);
      declare
         Sent : constant Byte_Array := Take (P);
      begin
         Check ("mqtt5 client: protocol level 5",
                Sent'Length > 8 and then Sent (Sent'First) = 16#10#
                and then Sent (Sent'First + 8) = 5);
      end;

      --  CONNACK: flags 0, reason 0, properties: Receive Max 10,
      --  Maximum QoS 1, Retain Available 1
      Feed (P, [16#20#, 10, 0, 0, 7,
                16#21#, 0, 10,
                16#24#, 1,
                16#25#, 1]);
      Step (C, P, 0, St);
      Check ("mqtt5 client: Connected, server limits kept",
             St = Ok and then State_Of (C) = Connected
             and then Server_Receive_Maximum_Of (C) = 10
             and then Server_Maximum_QoS_Of (C) = 1
             and then Server_Retain_Available_Of (C));

      Publish (C, P, "t/1", Bytes ("a"), At_Least_Once, False, 0, St);
      Check ("mqtt5 client: PUBLISH QoS 1", St = Ok
             and then Pending_Of (C) = 1);
      declare
         Sent : constant Byte_Array := Take (P);
      begin
         Check ("mqtt5 client: PUBLISH has Property Length 0",
                Sent (Sent'First) = 16#32#);
      end;
      Feed (P, [16#40#, 2, 0, 1]);
      Step (C, P, 0, St);
      Check ("mqtt5 client: PUBACK clears pending",
             St = Ok and then Pending_Of (C) = 0);

      Subscribe (C, P, "t/#", At_Least_Once, 0, St);
      declare
         Discard : constant Byte_Array := Take (P);
         pragma Unreferenced (Discard);
      begin
         null;
      end;
      Feed (P, [16#90#, 4, 0, 2, 0, 1]);
      Step (C, P, 0, St);
      Check ("mqtt5 client: SUBACK granted QoS 1",
             Request_Of (C) = Granted_At_Least_Once);

      Feed (P, [16#30#, 8, 0, 3] & Bytes ("t/1") & [0] & Bytes ("hi"));
      Step (C, P, 0, St);
      Next (C, TF, TL, PF, PL, Found);
      Check ("mqtt5 client: PUBLISH delivered",
             Found and then Text_Of (C, TF, TL) = "t/1"
             and then Text_Of (C, PF, PL) = "hi");
      Release (C);

      Feed (P, [16#E0#, 2, 16#8E#, 0]);
      Step (C, P, 0, St);
      Check ("mqtt5 client: server DISCONNECT closes",
             State_Of (C) = Failed
             and then Server_Disconnected_Of (C)
             and then Reason_Code_Of (C) = 16#8E#);
   end Client_Cases;

   procedure Run is
   begin
      Codec_Cases;
      Client_Cases;
   end Run;
end Mqtt5_Tests;
