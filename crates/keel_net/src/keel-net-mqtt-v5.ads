--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.MQTT.V5 (experimental): MQTT 5.0 control packets with
--  their properties, built into and parsed from caller arrays, in
--  SPARK and proved free of run-time errors. Section and rule numbers
--  are those of OASIS "MQTT Version 5.0" (2019). Only the packets a
--  QoS 0 and 1 client sends and receives are here (design decision
--  9), and the fixed header is the 3.1.1 one, read by
--  Keel.Net.MQTT.Codec.Parse_Header.
with Interfaces; use Interfaces;
with Keel.Net.MQTT.Codec;

package Keel.Net.MQTT.V5
  with SPARK_Mode
is
   use Codec;
   subtype Codec_Status is Codec.Codec_Status;
   Max_VBI : constant := 268_435_455;      --  section 1.5.5

   --  Property identifiers, section 2.2.2.2, Table 2-4
   Payload_Format_Indicator          : constant := 16#01#;
   Message_Expiry_Interval           : constant := 16#02#;
   Content_Type                      : constant := 16#03#;
   Response_Topic                    : constant := 16#08#;
   Correlation_Data                  : constant := 16#09#;
   Subscription_Identifier           : constant := 16#0B#;
   Session_Expiry_Interval           : constant := 16#11#;
   Assigned_Client_Identifier        : constant := 16#12#;
   Server_Keep_Alive                 : constant := 16#13#;
   Authentication_Method             : constant := 16#15#;
   Authentication_Data               : constant := 16#16#;
   Request_Problem_Information       : constant := 16#17#;
   Will_Delay_Interval               : constant := 16#18#;
   Request_Response_Information      : constant := 16#19#;
   Response_Information              : constant := 16#1A#;
   Server_Reference                  : constant := 16#1C#;
   Reason_String                     : constant := 16#1F#;
   Receive_Maximum                   : constant := 16#21#;
   Topic_Alias_Maximum               : constant := 16#22#;
   Topic_Alias                       : constant := 16#23#;
   Maximum_QoS                       : constant := 16#24#;
   Retain_Available                  : constant := 16#25#;
   User_Property                     : constant := 16#26#;
   Maximum_Packet_Size               : constant := 16#27#;
   Wildcard_Subscription_Available   : constant := 16#28#;
   Subscription_Identifier_Available : constant := 16#29#;
   Shared_Subscription_Available     : constant := 16#2A#;

   --  What the client keeps from the properties of the packets it gets
   type Property_Summary is record
      --  Each <absent>_Of below tells whether the property was there
      Session_Expiry      : Unsigned_32 := 0;
      Receive_Maximum     : Natural := 65_535;
      Maximum_QoS         : Natural := 2;
      Retain_Available    : Boolean := True;
      Maximum_Packet_Size : Natural := 0;       --  0: absent, no limit
      Assigned_Client_Id_First, Assigned_Client_Id_Length : Natural := 0;
      Server_Keep_Alive   : Natural := 0;
      Has_Server_Keep_Alive : Boolean := False;
      Reason_First, Reason_Length : Natural := 0;
      Topic_Alias         : Natural := 0;
      --  PUBLISH subscription identifiers: the last one, and how many
      Subscription_Ids    : Natural := 0;
      Subscription_Id     : Natural := 0;
      Response_Topic_First, Response_Topic_Length : Natural := 0;
      Server_Reference_First, Server_Reference_Length : Natural := 0;
      User_Properties     : Natural := 0;
   end record;

   --  Section 1.5.5: a Variable Byte Integer at offset Pos (from
   --  Packet'First). Malformed: more than four bytes, a fifth byte
   --  implied, or not the shortest form (a last byte of 0 after the
   --  first). Incomplete is not reported: a packet is parsed whole.
   procedure Parse_VBI
     (Packet : Byte_Array; Pos : Natural; Value : out Natural;
      Size : out Natural; Stat : out Codec_Status)
     with Pre  => Pos <= Packet'Length,
          Post => (if Stat = Ok
                   then Size in 1 .. 4 and then Size <= Packet'Length - Pos
                        and then Value <= Max_VBI
                   else Value = 0 and then Size = 0);

   --  The properties of a packet, from offset Pos for Length bytes:
   --  every property well-formed, of a kind allowed in packet Kind,
   --  and not repeated unless the standard allows it (User Property,
   --  and Subscription Identifier in PUBLISH). First/Last bound the
   --  property block. Malformed also for an unknown identifier
   --  [MQTT-2.2.2-1 implied by Table 2-4], a value out of range
   --  (Receive Maximum 0, Maximum QoS > 2, a flag > 1), or a Topic
   --  Alias, which the client never allows by sending Topic Alias
   --  Maximum 0 [MQTT-3.3.2-8].
   procedure Parse_Properties
     (Packet : Byte_Array; Pos, Length : Natural; Kind : Codec.Packet_Kind;
      Summary : out Property_Summary; Stat : out Codec_Status)
     with Pre => Pos <= Packet'Length
                 and then Length <= Packet'Length - Pos;

   ----------------------------------------------------------------
   --  Building, from Output'First
   ----------------------------------------------------------------

   --  CONNECT, section 3.1, protocol level 5, Clean Start, no will.
   --  Properties: Session Expiry Interval if not 0, Receive Maximum
   --  if not 65535, and Maximum Packet Size if not 0 (the largest
   --  packet the client accepts). Same rules as 3.1.1 for names.
   procedure Build_Connect
     (Output : in out Byte_Array; Client_Id : String;
      Keep_Alive : Unsigned_16; Username : String; Password : Byte_Array;
      Session_Expiry : Unsigned_32; Receive_Max : Unsigned_16;
      Max_Packet : Natural; Length : out Natural; Stat : out Codec_Status)
     with Pre  => Max_Packet <= Max_VBI,
          Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   --  PUBLISH, section 3.3, with an empty Property Length (0)
   procedure Build_Publish
     (Output : in out Byte_Array; Topic : String; Payload : Byte_Array;
      Level : QoS; Retain : Boolean; Id : Unsigned_16;
      Length : out Natural; Stat : out Codec_Status)
     with Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   --  PUBACK, section 3.4: packet identifier only (reason code 0)
   procedure Build_Puback
     (Output : in out Byte_Array; Id : Unsigned_16;
      Length : out Natural; Stat : out Codec_Status)
     renames Codec.Build_Puback;

   --  SUBSCRIBE, section 3.8, one filter, empty properties
   procedure Build_Subscribe
     (Output : in out Byte_Array; Id : Unsigned_16; Filter : String;
      Level : QoS; Length : out Natural; Stat : out Codec_Status)
     with Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   --  UNSUBSCRIBE, section 3.10, one filter, empty properties
   procedure Build_Unsubscribe
     (Output : in out Byte_Array; Id : Unsigned_16; Filter : String;
      Length : out Natural; Stat : out Codec_Status)
     with Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   --  DISCONNECT, section 3.14, reason code 0, no properties
   procedure Build_Disconnect
     (Output : in out Byte_Array; Length : out Natural;
      Stat : out Codec_Status)
     with Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   ----------------------------------------------------------------
   --  Parsing a whole packet: Packet holds the fixed header (Header
   --  bytes) and the rest, nothing more.
   ----------------------------------------------------------------

   --  CONNACK, section 3.2: flags (bit 0 Session Present), reason
   --  code (Table 3-1), properties
   procedure Parse_Connack
     (Packet : Byte_Array; Header : Natural; Session_Present : out Boolean;
      Reason : out Byte; Summary : out Property_Summary;
      Stat : out Codec_Status)
     with Pre => Header in 2 .. 5 and then Header <= Packet'Length;

   --  PUBLISH, section 3.3: as Codec.Parse_Publish, then properties
   procedure Parse_Publish
     (Packet : Byte_Array; Header : Natural; Flags : Byte;
      Level : out QoS; Retain, Dup : out Boolean; Id : out Unsigned_16;
      Topic_First, Topic_Length : out Natural;
      Payload_First, Payload_Length : out Natural;
      Summary : out Property_Summary; Stat : out Codec_Status)
     with Pre  => Header in 2 .. 5 and then Header <= Packet'Length,
          Post => (if Stat = Ok
                   then Topic_Length >= 1
                        and then Topic_First >= Packet'First
                        and then Topic_First - Packet'First
                                 <= Packet'Length - Topic_Length
                        and then Payload_First >= Packet'First
                        and then Payload_First - Packet'First
                                 <= Packet'Length - Payload_Length);

   --  PUBACK, section 3.4: identifier, then optional reason code
   --  (0 if absent) and properties. Reason codes 16#00#, 16#10#,
   --  16#80#, 16#83#, 16#87#, 16#90#, 16#91#, 16#97#, 16#99#.
   procedure Parse_Puback
     (Packet : Byte_Array; Header : Natural; Id : out Unsigned_16;
      Reason : out Byte; Summary : out Property_Summary;
      Stat : out Codec_Status)
     with Pre => Header in 2 .. 5 and then Header <= Packet'Length;

   --  SUBACK, section 3.9, one reason code for the one filter:
   --  16#00#, 16#01#, 16#02#, or >= 16#80# failure
   procedure Parse_Suback
     (Packet : Byte_Array; Header : Natural; Id : out Unsigned_16;
      Reason : out Byte; Summary : out Property_Summary;
      Stat : out Codec_Status)
     with Pre => Header in 2 .. 5 and then Header <= Packet'Length;

   --  UNSUBACK, section 3.11, one reason code: 16#00#, 16#11#, or
   --  >= 16#80#
   procedure Parse_Unsuback
     (Packet : Byte_Array; Header : Natural; Id : out Unsigned_16;
      Reason : out Byte; Summary : out Property_Summary;
      Stat : out Codec_Status)
     with Pre => Header in 2 .. 5 and then Header <= Packet'Length;

   --  DISCONNECT from the server, section 3.14: optional reason code
   --  and properties
   procedure Parse_Disconnect
     (Packet : Byte_Array; Header : Natural; Reason : out Byte;
      Summary : out Property_Summary; Stat : out Codec_Status)
     with Pre => Header in 2 .. 5 and then Header <= Packet'Length;
end Keel.Net.MQTT.V5;
