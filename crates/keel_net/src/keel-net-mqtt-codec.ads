--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.MQTT.Codec (experimental): MQTT 3.1.1 control packets,
--  built into and parsed from caller arrays, in SPARK and proved free
--  of run-time errors. Section and rule numbers are those of OASIS
--  "MQTT Version 3.1.1" (2014). Only the packets a QoS 0 and 1 client
--  sends and receives are here (design decision 9).
with Interfaces; use Interfaces;

package Keel.Net.MQTT.Codec
  with SPARK_Mode
is
   --  Section 2.2.3: four bytes of Remaining Length at most
   Max_Remaining : constant := 268_435_455;
   Max_String    : constant := 65_535;   --  section 1.5.3

   --  Section 2.2.1, Table 2.1
   type Packet_Kind is
     (Reserved_0, Connect_Packet, Connack, Publish_Packet, Puback, Pubrec,
      Pubrel, Pubcomp, Subscribe_Packet, Suback, Unsubscribe_Packet,
      Unsuback, Pingreq, Pingresp, Disconnect_Packet, Reserved_15);

   type Codec_Status is
     (Ok,
      Incomplete,      --  the input ends inside the fixed header
      Malformed,       --  breaks a rule of the standard
      Unsupported,     --  well-formed, but QoS 2
      Invalid,         --  an argument the standard does not allow
      No_Room);        --  the output is too small

   --  The bytes Remaining Length N takes
   function Length_Size (N : Natural) return Positive is
     (if N < 128 then 1 elsif N < 16_384 then 2
      elsif N < 2_097_152 then 3 else 4)
     with Pre => N <= Max_Remaining;

   --  A fixed header, section 2.2: Ok gives the kind, the four flag
   --  bits, the Remaining Length and the header's own size. The packet
   --  is whole once Input holds Header + Remaining bytes. Malformed:
   --  a reserved kind, flags other than Table 2.2's [MQTT-2.2.2-2], a
   --  fifth length byte, or a length not in its shortest form.
   procedure Parse_Header
     (Input : Byte_Array; Kind : out Packet_Kind; Flags : out Byte;
      Remaining : out Natural; Header : out Natural;
      Stat : out Codec_Status)
     with Post => (if Stat = Ok
                   then Header in 2 .. 5 and then Header <= Input'Length
                        and then Remaining <= Max_Remaining
                        and then Flags <= 15
                   else Header = 0 and then Remaining = 0);

   --  UTF-8 with no U+0000 [MQTT-1.5.3-1], [MQTT-1.5.3-2]
   function Valid_Text (S : Byte_Array) return Boolean;
   --  A topic name: 1 .. 65535 bytes of text, no wildcard
   --  [MQTT-4.7.3-1], [MQTT-3.3.2-2]
   function Valid_Topic_Name (Topic : String) return Boolean
     with Post => (if Valid_Topic_Name'Result
                   then Topic'Length in 1 .. Max_String);
   --  A topic filter: "#" only last and as a whole level, "+" only as
   --  a whole level [MQTT-4.7.1-2], [MQTT-4.7.1-3]
   function Valid_Topic_Filter (Filter : String) return Boolean
     with Post => (if Valid_Topic_Filter'Result
                   then Filter'Length in 1 .. Max_String);

   ----------------------------------------------------------------
   --  Building, from Output'First. Length is 0 unless Stat is Ok.
   ----------------------------------------------------------------

   --  CONNECT, section 3.1, with a clean session, no will. A password
   --  needs a user name [MQTT-3.1.2-22]; an empty user name means
   --  none.
   procedure Build_Connect
     (Output : in out Byte_Array; Client_Id : String;
      Keep_Alive : Unsigned_16; Username : String; Password : Byte_Array;
      Length : out Natural; Stat : out Codec_Status)
     with Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   --  PUBLISH, section 3.3. At_Least_Once needs Id /= 0
   --  [MQTT-2.3.1-1].
   procedure Build_Publish
     (Output : in out Byte_Array; Topic : String; Payload : Byte_Array;
      Level : QoS; Retain : Boolean; Id : Unsigned_16;
      Length : out Natural; Stat : out Codec_Status)
     with Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   --  PUBACK, section 3.4
   procedure Build_Puback
     (Output : in out Byte_Array; Id : Unsigned_16;
      Length : out Natural; Stat : out Codec_Status)
     with Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   --  SUBSCRIBE with one filter, section 3.8
   procedure Build_Subscribe
     (Output : in out Byte_Array; Id : Unsigned_16; Filter : String;
      Level : QoS; Length : out Natural; Stat : out Codec_Status)
     with Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   --  UNSUBSCRIBE with one filter, section 3.10
   procedure Build_Unsubscribe
     (Output : in out Byte_Array; Id : Unsigned_16; Filter : String;
      Length : out Natural; Stat : out Codec_Status)
     with Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   --  PINGREQ (section 3.12) or DISCONNECT (section 3.14)
   procedure Build_Empty
     (Output : in out Byte_Array; Kind : Packet_Kind;
      Length : out Natural; Stat : out Codec_Status)
     with Pre  => Kind in Pingreq | Disconnect_Packet,
          Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   ----------------------------------------------------------------
   --  Parsing a whole packet: Packet holds the fixed header (Header
   --  bytes, from Parse_Header) and the rest, nothing more.
   ----------------------------------------------------------------

   --  CONNACK, section 3.2: Remaining Length 2, reserved bits 0
   procedure Parse_Connack
     (Packet : Byte_Array; Header : Natural;
      Session_Present : out Boolean; Code : out Byte;
      Stat : out Codec_Status)
     with Pre => Header in 2 .. 5 and then Header <= Packet'Length;

   --  PUBLISH, section 3.3. The topic and payload are left in Packet:
   --  their first index and length. Malformed: both QoS bits set
   --  [MQTT-3.3.1-4], DUP with QoS 0 [MQTT-3.3.1-2], a topic that is
   --  not a valid name, a zero packet identifier. Unsupported: QoS 2.
   procedure Parse_Publish
     (Packet : Byte_Array; Header : Natural; Flags : Byte;
      Level : out QoS; Retain, Dup : out Boolean; Id : out Unsigned_16;
      Topic_First, Topic_Length : out Natural;
      Payload_First, Payload_Length : out Natural;
      Stat : out Codec_Status)
     with Pre  => Header in 2 .. 5 and then Header <= Packet'Length,
          Post => (if Stat = Ok
                   then Topic_Length >= 1
                        and then Topic_First >= Packet'First
                        and then Topic_First - Packet'First
                                 <= Packet'Length - Topic_Length
                        and then Payload_First >= Packet'First
                        and then Payload_First - Packet'First
                                 <= Packet'Length - Payload_Length);

   --  PUBACK (3.4) or UNSUBACK (3.11): Remaining Length 2, Id /= 0
   procedure Parse_Ack
     (Packet : Byte_Array; Header : Natural; Id : out Unsigned_16;
      Stat : out Codec_Status)
     with Pre => Header in 2 .. 5 and then Header <= Packet'Length;

   --  SUBACK for one filter, section 3.9: Code 0, 1, 2 or 16#80#
   procedure Parse_Suback
     (Packet : Byte_Array; Header : Natural; Id : out Unsigned_16;
      Code : out Byte; Stat : out Codec_Status)
     with Pre => Header in 2 .. 5 and then Header <= Packet'Length;
end Keel.Net.MQTT.Codec;
