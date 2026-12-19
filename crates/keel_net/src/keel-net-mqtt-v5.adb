--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.MQTT.V5
  with SPARK_Mode
is
   function At_Pos (Packet : Byte_Array; K : Natural) return Byte is
     (Packet (Packet'First + K))
     with Pre => K < Packet'Length;

   function Scale (K : Natural) return Natural is
     (case K is
        when 0 => 1,
        when 1 => 128,
        when 2 => 16_384,
        when others => 2_097_152)
     with Pre => K <= 3;

   procedure Parse_VBI
     (Packet : Byte_Array; Pos : Natural; Value : out Natural;
      Size : out Natural; Stat : out Codec_Status)
   is
      V : Natural := 0;
      B : Byte;
   begin
      Value := 0;
      Size := 0;
      Stat := Malformed;
      for K in 0 .. 3 loop
         pragma Loop_Invariant (V < Scale (K));
         if K >= Packet'Length - Pos then
            return;
         end if;
         B := At_Pos (Packet, Pos + K);
         V := V + Natural (B mod 128) * Scale (K);
         if B < 128 then
            if K > 0 and then B = 0 then
               return;                     --  not the shortest form
            end if;
            Value := V;
            Size := K + 1;
            Stat := Ok;
            return;
         end if;
      end loop;
      --  more than four bytes
   end Parse_VBI;

   --  Property data types
   type Prop_Type is
     (T_Byte, T_U16, T_U32, T_VBI, T_String, T_Binary, T_Pair, T_None);

   function Type_Of (Id : Byte) return Prop_Type is
     (case Id is
        when Payload_Format_Indicator | Request_Problem_Information
           | Request_Response_Information | Maximum_QoS | Retain_Available
           | Wildcard_Subscription_Available
           | Subscription_Identifier_Available
           | Shared_Subscription_Available => T_Byte,
        when Server_Keep_Alive | Receive_Maximum | Topic_Alias_Maximum
           | Topic_Alias => T_U16,
        when Message_Expiry_Interval | Session_Expiry_Interval
           | Will_Delay_Interval | Maximum_Packet_Size => T_U32,
        when Subscription_Identifier => T_VBI,
        when Content_Type | Response_Topic | Assigned_Client_Identifier
           | Authentication_Method | Response_Information
           | Server_Reference | Reason_String => T_String,
        when Correlation_Data | Authentication_Data => T_Binary,
        when User_Property => T_Pair,
        when others => T_None);

   --  Allowed in packet Kind (Tables 3-x property lists)
   function Allowed (Id : Byte; Kind : Codec.Packet_Kind) return Boolean is
     (case Kind is
        when Codec.Connack =>
          Id in Payload_Format_Indicator .. Shared_Subscription_Available
          and then Id in Session_Expiry_Interval
             | Assigned_Client_Identifier | Server_Keep_Alive
             | Authentication_Method | Authentication_Data
             | Response_Information | Server_Reference | Reason_String
             | Receive_Maximum | Topic_Alias_Maximum | Maximum_QoS
             | Retain_Available | User_Property | Maximum_Packet_Size
             | Wildcard_Subscription_Available
             | Subscription_Identifier_Available
             | Shared_Subscription_Available,
        when Codec.Publish_Packet =>
          Id in Payload_Format_Indicator | Message_Expiry_Interval
             | Content_Type | Response_Topic | Correlation_Data
             | Subscription_Identifier | Topic_Alias | User_Property,
        when Codec.Puback =>
          Id in Reason_String | User_Property,
        when Codec.Suback | Codec.Unsuback =>
          Id in Reason_String | User_Property,
        when Codec.Disconnect_Packet =>
          Id in Session_Expiry_Interval | Server_Reference | Reason_String
             | User_Property,
        when others => False);

   function Valid_Text (S : Byte_Array) return Boolean renames
     Codec.Valid_Text;

   procedure Parse_Properties
     (Packet : Byte_Array; Pos, Length : Natural; Kind : Codec.Packet_Kind;
      Summary : out Property_Summary; Stat : out Codec_Status)
   is
      Seen : array (Byte range 1 .. 16#2A#) of Boolean := [others => False];
      K : Natural := Pos;
      End_Pos : constant Natural := Pos + Length;
      Before : Natural;
      Id : Byte;
      T : Prop_Type;
      V : Natural;
      Size, N : Natural;
   begin
      Summary := (others => <>);
      Stat := Malformed;
      while K < End_Pos loop
         pragma Loop_Invariant (K in Pos .. End_Pos);
         pragma Loop_Invariant (End_Pos <= Packet'Length);
         pragma Loop_Variant (Increases => K);
         Before := K;
         Id := At_Pos (Packet, K);
         T := Type_Of (Id);
         if T = T_None or else not Allowed (Id, Kind) then
            return;
         end if;
         if Seen (Id) and then Id /= User_Property
           and then not (Id = Subscription_Identifier
                         and then Kind = Codec.Publish_Packet)
         then
            return;                         --  repeated
         end if;
         Seen (Id) := True;
         K := K + 1;

         case T is
            when T_Byte =>
               if K >= End_Pos then
                  return;
               end if;
               V := Natural (At_Pos (Packet, K));
               K := K + 1;
               if Id in Payload_Format_Indicator
                  | Request_Problem_Information
                  | Request_Response_Information | Retain_Available
                  | Wildcard_Subscription_Available
                  | Subscription_Identifier_Available
                  | Shared_Subscription_Available
                 and then V > 1
               then
                  return;
               elsif Id = Maximum_QoS then
                  if V > 2 then
                     return;
                  end if;
                  Summary.Maximum_QoS := V;
               elsif Id = Retain_Available then
                  Summary.Retain_Available := V = 1;
               end if;

            when T_U16 =>
               if End_Pos - K < 2 then
                  return;
               end if;
               V := Natural (At_Pos (Packet, K)) * 256
                    + Natural (At_Pos (Packet, K + 1));
               K := K + 2;
               if Id = Receive_Maximum then
                  if V = 0 then
                     return;
                  end if;
                  Summary.Receive_Maximum := V;
               elsif Id = Topic_Alias then
                  --  The client sends no Topic Alias Maximum, so 0
                  return;
               elsif Id = Server_Keep_Alive then
                  Summary.Server_Keep_Alive := V;
                  Summary.Has_Server_Keep_Alive := True;
               end if;

            when T_U32 =>
               if End_Pos - K < 4 then
                  return;
               end if;
               declare
                  W : Unsigned_32 := 0;
               begin
                  for J in 0 .. 3 loop
                     W := Shift_Left (W, 8)
                          or Unsigned_32 (At_Pos (Packet, K + J));
                  end loop;
                  K := K + 4;
                  if Id = Session_Expiry_Interval then
                     Summary.Session_Expiry := W;
                  elsif Id = Maximum_Packet_Size then
                     if W = 0 or else W > Unsigned_32 (Natural'Last)
                     then
                        return;
                     end if;
                     Summary.Maximum_Packet_Size := Natural (W);
                  end if;
               end;

            when T_VBI =>
               Parse_VBI (Packet, K, V, Size, Stat);
               if Stat /= Ok or else Size > End_Pos - K or else V = 0 then
                  Stat := Malformed;
                  return;
               end if;
               K := K + Size;
               Summary.Subscription_Id := V;
               if Summary.Subscription_Ids < Natural'Last then
                  Summary.Subscription_Ids := Summary.Subscription_Ids + 1;
               end if;

            when T_String | T_Binary | T_Pair =>
               for Part in 1 .. (if T = T_Pair then 2 else 1) loop
                  pragma Loop_Invariant (K <= End_Pos);
                  if End_Pos - K < 2 then
                     Stat := Malformed;
                     return;
                  end if;
                  N := Natural (At_Pos (Packet, K)) * 256
                       + Natural (At_Pos (Packet, K + 1));
                  K := K + 2;
                  if N > End_Pos - K then
                     Stat := Malformed;
                     return;
                  end if;
                  if T /= T_Binary
                    and then not Valid_Text
                      (Packet (Packet'First + K .. Packet'First + K + N - 1))
                  then
                     Stat := Malformed;
                     return;
                  end if;
                  if Part = 1 then
                     if Id = Assigned_Client_Identifier then
                        Summary.Assigned_Client_Id_First := Packet'First + K;
                        Summary.Assigned_Client_Id_Length := N;
                     elsif Id = Reason_String then
                        Summary.Reason_First := Packet'First + K;
                        Summary.Reason_Length := N;
                     elsif Id = Response_Topic then
                        Summary.Response_Topic_First := Packet'First + K;
                        Summary.Response_Topic_Length := N;
                     elsif Id = Server_Reference then
                        Summary.Server_Reference_First := Packet'First + K;
                        Summary.Server_Reference_Length := N;
                     end if;
                  end if;
                  K := K + N;
               end loop;
               if Id = User_Property
                 and then Summary.User_Properties < Natural'Last
               then
                  Summary.User_Properties := Summary.User_Properties + 1;
               end if;

            when T_None =>
               return;
         end case;
         if K <= Before then
            Stat := Malformed;
            return;
         end if;
      end loop;
      Stat := Ok;
   end Parse_Properties;

   ----------------------------------------------------------------
   --  Builders. The 3.1.1 builders are reused where the bytes match.
   ----------------------------------------------------------------

   procedure Put_Byte (Output : in out Byte_Array; Pos : in out Natural; B : Byte)
     with Pre  => Pos < Output'Length,
          Post => Pos = Pos'Old + 1
   is
   begin
      Output (Output'First + Pos) := B;
      Pos := Pos + 1;
   end Put_Byte;

   procedure Put_U16
     (Output : in out Byte_Array; Pos : in out Natural; V : Unsigned_16)
     with Pre  => Output'Length >= 2 and then Pos <= Output'Length - 2,
          Post => Pos = Pos'Old + 2
   is
   begin
      Put_Byte (Output, Pos, Byte (Shift_Right (V, 8)));
      Put_Byte (Output, Pos, Byte (V and 16#FF#));
   end Put_U16;

   procedure Put_U32
     (Output : in out Byte_Array; Pos : in out Natural; V : Unsigned_32)
     with Pre  => Output'Length >= 4 and then Pos <= Output'Length - 4,
          Post => Pos = Pos'Old + 4
   is
   begin
      for J in 0 .. 3 loop
         pragma Loop_Invariant (Pos = Pos'Loop_Entry + J);
         Put_Byte (Output, Pos, Byte (Shift_Right (V, 24 - 8 * J) and 16#FF#));
      end loop;
   end Put_U32;

   function VBI_Size (N : Natural) return Positive is
     (Codec.Length_Size (N))
     with Pre => N <= Max_VBI;

   procedure Put_VBI
     (Output : in out Byte_Array; Pos : in out Natural; N : Natural)
     with Pre  => N <= Max_VBI and then Pos <= Output'Length
                  and then VBI_Size (N) <= Output'Length - Pos,
          Post => Pos = Pos'Old + VBI_Size (N)
   is
      V : Natural := N;
      Size : constant Positive := VBI_Size (N);
      B : Byte;
   begin
      for K in 1 .. Size loop
         pragma Loop_Invariant (Pos = Pos'Loop_Entry + K - 1);
         B := Byte (V mod 128);
         V := V / 128;
         if K < Size then
            B := B + 128;
         end if;
         Put_Byte (Output, Pos, B);
      end loop;
   end Put_VBI;

   procedure Put_String
     (Output : in out Byte_Array; Pos : in out Natural; S : String)
     with Pre  => S'Length <= Codec.Max_String and then Pos <= Output'Length
                  and then S'Length + 2 <= Output'Length - Pos,
          Post => Pos = Pos'Old + S'Length + 2
   is
   begin
      Put_U16 (Output, Pos, Unsigned_16 (S'Length));
      for K in Natural range 0 .. S'Length - 1 loop
         pragma Loop_Invariant (Pos = Pos'Loop_Entry + K);
         Put_Byte (Output, Pos, Character'Pos (S (S'First + K)));
      end loop;
   end Put_String;

   procedure Put_Data
     (Output : in out Byte_Array; Pos : in out Natural; D : Byte_Array)
     with Pre  => D'Length <= Output'Length - Pos
                  and then Pos <= Output'Length,
          Post => Pos = Pos'Old + D'Length
   is
   begin
      for K in Natural range 0 .. D'Length - 1 loop
         pragma Loop_Invariant (Pos = Pos'Loop_Entry + K);
         Put_Byte (Output, Pos, D (D'First + K));
      end loop;
   end Put_Data;

   function Room (Output : Byte_Array; Remaining : Natural) return Boolean is
     (Remaining <= Codec.Max_Remaining
      and then Output'Length >= 1 + Codec.Length_Size (Remaining)
      and then Remaining
               <= Output'Length - 1 - Codec.Length_Size (Remaining));

   function To_Bytes (S : String) return Byte_Array
     with Pre  => S'Length <= Codec.Max_String,
          Post => To_Bytes'Result'Length = S'Length
   is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for K in R'Range loop
         R (K) := Character'Pos (S (S'First + K));
      end loop;
      return R;
   end To_Bytes;

   procedure Build_Connect
     (Output : in out Byte_Array; Client_Id : String;
      Keep_Alive : Unsigned_16; Username : String; Password : Byte_Array;
      Session_Expiry : Unsigned_32; Receive_Max : Unsigned_16;
      Max_Packet : Natural; Length : out Natural; Stat : out Codec_Status)
   is
      Pos : Natural := 0;
      Remaining : Natural;
      Props     : Natural := 0;
      Flags : Byte := 16#02#;                        --  Clean Start
   begin
      Length := 0;
      if Client_Id'Length > Codec.Max_String
        or else Username'Length > Codec.Max_String
        or else Password'Length > Codec.Max_String
        or else (Username'Length = 0 and then Password'Length > 0)
        or else not Valid_Text (To_Bytes (Client_Id))
        or else not Valid_Text (To_Bytes (Username))
        or else Receive_Max = 0
      then
         Stat := Invalid;
         return;
      end if;
      if Session_Expiry /= 0 then
         Props := Props + 5;
      end if;
      if Receive_Max /= 65_535 then
         Props := Props + 3;
      end if;
      if Max_Packet /= 0 then
         Props := Props + 5;
      end if;
      --  Variable header: 10 bytes, Property Length (1, Props < 128)
      Remaining := 10 + 1 + Props + 2 + Client_Id'Length;
      if Username'Length > 0 then
         Remaining := Remaining + 2 + Username'Length;
         Flags := Flags or 16#80#;
      end if;
      if Password'Length > 0 then
         Remaining := Remaining + 2 + Password'Length;
         Flags := Flags or 16#40#;
      end if;
      if not Room (Output, Remaining) then
         Stat := No_Room;
         return;
      end if;
      Put_Byte (Output, Pos, 16#10#);
      Put_VBI (Output, Pos, Remaining);
      Put_String (Output, Pos, "MQTT");
      Put_Byte (Output, Pos, 5);                     --  level 5
      Put_Byte (Output, Pos, Flags);
      Put_U16 (Output, Pos, Keep_Alive);
      Put_Byte (Output, Pos, Byte (Props));
      if Session_Expiry /= 0 then
         Put_Byte (Output, Pos, Session_Expiry_Interval);
         Put_U32 (Output, Pos, Session_Expiry);
      end if;
      if Receive_Max /= 65_535 then
         Put_Byte (Output, Pos, Receive_Maximum);
         Put_U16 (Output, Pos, Receive_Max);
      end if;
      if Max_Packet /= 0 then
         Put_Byte (Output, Pos, Maximum_Packet_Size);
         Put_U32 (Output, Pos, Unsigned_32 (Max_Packet));
      end if;
      Put_String (Output, Pos, Client_Id);
      if Username'Length > 0 then
         Put_String (Output, Pos, Username);
      end if;
      if Password'Length > 0 then
         Put_U16 (Output, Pos, Unsigned_16 (Password'Length));
         Put_Data (Output, Pos, Password);
      end if;
      Length := Pos;
      Stat := Ok;
   end Build_Connect;

   procedure Build_Publish
     (Output : in out Byte_Array; Topic : String; Payload : Byte_Array;
      Level : QoS; Retain : Boolean; Id : Unsigned_16;
      Length : out Natural; Stat : out Codec_Status)
   is
      Pos : Natural := 0;
      Remaining : Natural;
   begin
      Length := 0;
      if not Codec.Valid_Topic_Name (Topic)
        or else (Level = At_Least_Once and then Id = 0)
        or else Payload'Length > Codec.Max_Remaining
      then
         Stat := Invalid;
         return;
      end if;
      if Payload'Length > Codec.Max_Remaining - 5 - Topic'Length then
         Stat := Invalid;
         return;
      end if;
      Remaining := 2 + Topic'Length + 1 + Payload'Length
                   + (if Level = At_Least_Once then 2 else 0);
      if not Room (Output, Remaining) then
         Stat := No_Room;
         return;
      end if;
      Put_Byte (Output, Pos, 16#30#
                + (if Level = At_Least_Once then 2 else 0)
                + (if Retain then 1 else 0));
      Put_VBI (Output, Pos, Remaining);
      Put_String (Output, Pos, Topic);
      if Level = At_Least_Once then
         Put_U16 (Output, Pos, Id);
      end if;
      Put_Byte (Output, Pos, 0);                     --  Property Length 0
      Put_Data (Output, Pos, Payload);
      Length := Pos;
      Stat := Ok;
   end Build_Publish;

   procedure Build_Filter_Packet
     (Output : in out Byte_Array; First : Byte; Id : Unsigned_16;
      Filter : String; Options : Boolean; Requested : Byte;
      Length : out Natural; Stat : out Codec_Status)
     with Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0)
   is
      Pos : Natural := 0;
      Remaining : Natural;
   begin
      Length := 0;
      if Id = 0 or else not Codec.Valid_Topic_Filter (Filter) then
         Stat := Invalid;
         return;
      end if;
      Remaining := 2 + 1 + 2 + Filter'Length + (if Options then 1 else 0);
      if not Room (Output, Remaining) then
         Stat := No_Room;
         return;
      end if;
      Put_Byte (Output, Pos, First);
      Put_VBI (Output, Pos, Remaining);
      Put_U16 (Output, Pos, Id);
      Put_Byte (Output, Pos, 0);                     --  Property Length 0
      Put_String (Output, Pos, Filter);
      if Options then
         Put_Byte (Output, Pos, Requested);
      end if;
      Length := Pos;
      Stat := Ok;
   end Build_Filter_Packet;

   procedure Build_Subscribe
     (Output : in out Byte_Array; Id : Unsigned_16; Filter : String;
      Level : QoS; Length : out Natural; Stat : out Codec_Status) is
   begin
      Build_Filter_Packet (Output, 16#82#, Id, Filter, True,
                           QoS'Pos (Level), Length, Stat);
   end Build_Subscribe;

   procedure Build_Unsubscribe
     (Output : in out Byte_Array; Id : Unsigned_16; Filter : String;
      Length : out Natural; Stat : out Codec_Status) is
   begin
      Build_Filter_Packet (Output, 16#A2#, Id, Filter, False, 0,
                           Length, Stat);
   end Build_Unsubscribe;

   ----------------------------------------------------------------

   function U16 (Packet : Byte_Array; Offset : Natural) return Unsigned_16 is
     (Shift_Left (Unsigned_16 (At_Pos (Packet, Offset)), 8)
      or Unsigned_16 (At_Pos (Packet, Offset + 1)))
     with Pre => Packet'Length >= 2 and then Offset <= Packet'Length - 2;

   --  The property block at Pos: its length VBI then the properties
   procedure Properties_At
     (Packet : Byte_Array; Pos : Natural; Kind : Codec.Packet_Kind;
      Next : out Natural; Summary : out Property_Summary;
      Stat : out Codec_Status)
     with Pre  => Pos <= Packet'Length,
          Post => Next <= Packet'Length
   is
      V, Size : Natural;
   begin
      Next := Pos;
      Parse_VBI (Packet, Pos, V, Size, Stat);
      if Stat /= Ok then
         Summary := (others => <>);
         return;
      end if;
      if V > Packet'Length - Pos - Size then
         Summary := (others => <>);
         Stat := Malformed;
         return;
      end if;
      Parse_Properties (Packet, Pos + Size, V, Kind, Summary, Stat);
      if Stat = Ok then
         Next := Pos + Size + V;
      end if;
   end Properties_At;

   function Connack_Reason_Ok (R : Byte) return Boolean is
     (R in 16#00# | 16#80# | 16#81# | 16#82# | 16#83# | 16#84# | 16#85#
         | 16#86# | 16#87# | 16#88# | 16#89# | 16#8A# | 16#8C# | 16#90#
         | 16#95# | 16#97# | 16#99# | 16#9A# | 16#9B# | 16#9C# | 16#9D#
         | 16#9F#);

   procedure Parse_Connack
     (Packet : Byte_Array; Header : Natural; Session_Present : out Boolean;
      Reason : out Byte; Summary : out Property_Summary;
      Stat : out Codec_Status)
   is
      Next : Natural;
   begin
      Session_Present := False;
      Reason := 0;
      Summary := (others => <>);
      if Packet'Length - Header < 3
        or else At_Pos (Packet, Header) > 1
      then
         Stat := Malformed;
         return;
      end if;
      Session_Present := At_Pos (Packet, Header) = 1;
      Reason := At_Pos (Packet, Header + 1);
      if not Connack_Reason_Ok (Reason) then
         Stat := Malformed;
         return;
      end if;
      Properties_At (Packet, Header + 2, Codec.Connack, Next, Summary, Stat);
      if Stat = Ok and then Next /= Packet'Length then
         Stat := Malformed;
      end if;
      --  A refused connection has no Session Present [MQTT-3.2.2-4]
      if Stat = Ok and then Reason /= 0 and then Session_Present then
         Stat := Malformed;
      end if;
   end Parse_Connack;

   procedure Parse_Publish
     (Packet : Byte_Array; Header : Natural; Flags : Byte;
      Level : out QoS; Retain, Dup : out Boolean; Id : out Unsigned_16;
      Topic_First, Topic_Length : out Natural;
      Payload_First, Payload_Length : out Natural;
      Summary : out Property_Summary; Stat : out Codec_Status)
   is
      Bits : constant Byte := (Flags / 2) mod 4;
      Pos : Natural := Header;
      N, Next : Natural;
   begin
      Level := At_Most_Once;
      Retain := (Flags and 1) /= 0;
      Dup := (Flags and 8) /= 0;
      Id := 0;
      Topic_First := Packet'First;
      Topic_Length := 0;
      Payload_First := Packet'First;
      Payload_Length := 0;
      Summary := (others => <>);
      if Bits = 3 or else (Bits = 0 and then Dup) then
         Stat := Malformed;
         return;
      elsif Bits = 2 then
         Stat := Unsupported;
         return;
      end if;
      Level := (if Bits = 1 then At_Least_Once else At_Most_Once);
      if Packet'Length - Pos < 2 then
         Stat := Malformed;
         return;
      end if;
      N := Natural (U16 (Packet, Pos));
      Pos := Pos + 2;
      if Packet'Length - Pos < N then
         Stat := Malformed;
         return;
      end if;
      if N > 0 then
         declare
            Topic : constant Byte_Array :=
              Packet (Packet'First + Pos .. Packet'First + Pos + N - 1);
         begin
            if not Valid_Text (Topic)
              or else (for some B of Topic => B = Character'Pos ('+')
                                             or else B = Character'Pos ('#'))
            then
               Stat := Malformed;
               return;
            end if;
         end;
      end if;
      Topic_First := Packet'First + Pos;
      Topic_Length := N;
      Pos := Pos + N;
      if Level = At_Least_Once then
         if Packet'Length - Pos < 2 then
            Stat := Malformed;
            return;
         end if;
         Id := U16 (Packet, Pos);
         Pos := Pos + 2;
         if Id = 0 then
            Stat := Malformed;
            return;
         end if;
      end if;
      Properties_At (Packet, Pos, Codec.Publish_Packet, Next, Summary, Stat);
      if Stat /= Ok then
         return;
      end if;
      --  A zero-length topic needs a Topic Alias [MQTT-3.3.2-7]; the
      --  alias is refused above, so an empty topic is malformed
      if N = 0 then
         Stat := Malformed;
         return;
      end if;
      Payload_First := Packet'First + Next;
      Payload_Length := Packet'Length - Next;
      Stat := Ok;
   end Parse_Publish;

   --  PUBACK, SUBACK, UNSUBACK: id, optional reason and properties
   procedure Parse_Ack_Like
     (Packet : Byte_Array; Header : Natural; Kind : Codec.Packet_Kind;
      Id : out Unsigned_16; Reason : out Byte;
      Summary : out Property_Summary; Stat : out Codec_Status)
     with Pre => Header in 2 .. 5 and then Header <= Packet'Length
   is
      Next : Natural;
      Len : constant Natural := Packet'Length - Header;
   begin
      Id := 0;
      Reason := 0;
      Summary := (others => <>);
      if Len < 2 then
         Stat := Malformed;
         return;
      end if;
      Id := U16 (Packet, Header);
      if Id = 0 then
         Stat := Malformed;
         return;
      end if;
      if Len = 2 then
         --  Reason 0, no properties [MQTT-3.4.2-1]
         Stat := Ok;
         return;
      end if;
      Reason := At_Pos (Packet, Header + 2);
      if Reason not in 16#00# | 16#10# | 16#80# | 16#83# | 16#87#
                       | 16#90# | 16#91# | 16#97# | 16#99#
      then
         Stat := Malformed;
         return;
      end if;
      if Len = 3 then
         Stat := Ok;
         return;
      end if;
      Properties_At (Packet, Header + 3, Kind, Next, Summary, Stat);
      if Stat = Ok and then Next /= Packet'Length then
         Stat := Malformed;
      end if;
   end Parse_Ack_Like;

   procedure Parse_Puback
     (Packet : Byte_Array; Header : Natural; Id : out Unsigned_16;
      Reason : out Byte; Summary : out Property_Summary;
      Stat : out Codec_Status) is
   begin
      Parse_Ack_Like (Packet, Header, Codec.Puback, Id, Reason, Summary,
                      Stat);
   end Parse_Puback;

   --  SUBACK and UNSUBACK, sections 3.9 and 3.11: identifier,
   --  properties, then one reason code for the one filter.
   procedure Parse_Filter_Ack
     (Packet : Byte_Array; Header : Natural; Kind : Codec.Packet_Kind;
      Id : out Unsigned_16; Reason : out Byte;
      Summary : out Property_Summary; Stat : out Codec_Status)
     with Pre => Header in 2 .. 5 and then Header <= Packet'Length
   is
      Next : Natural;
   begin
      Id := 0;
      Reason := 0;
      Summary := (others => <>);
      if Packet'Length - Header < 4 then
         Stat := Malformed;
         return;
      end if;
      Id := U16 (Packet, Header);
      if Id = 0 then
         Stat := Malformed;
         return;
      end if;
      Properties_At (Packet, Header + 2, Kind, Next, Summary, Stat);
      if Stat /= Ok then
         return;
      end if;
      if Packet'Length - Next /= 1 then
         Stat := Malformed;
         return;
      end if;
      Reason := Packet (Packet'Last);
      if Kind = Codec.Suback then
         if Reason not in 0 .. 2
           and then Reason not in 16#80# | 16#83# | 16#87# | 16#8F#
                                  | 16#91# | 16#97# | 16#9E# | 16#A1#
                                  | 16#A2#
         then
            Stat := Malformed;
         end if;
      elsif Reason not in 16#00# | 16#11#
        and then Reason not in 16#80# | 16#83# | 16#87# | 16#8F#
                               | 16#91# | 16#97#
      then
         Stat := Malformed;
      end if;
   end Parse_Filter_Ack;

   procedure Parse_Suback
     (Packet : Byte_Array; Header : Natural; Id : out Unsigned_16;
      Reason : out Byte; Summary : out Property_Summary;
      Stat : out Codec_Status) is
   begin
      Parse_Filter_Ack (Packet, Header, Codec.Suback, Id, Reason, Summary,
                        Stat);
   end Parse_Suback;

   procedure Parse_Unsuback
     (Packet : Byte_Array; Header : Natural; Id : out Unsigned_16;
      Reason : out Byte; Summary : out Property_Summary;
      Stat : out Codec_Status) is
   begin
      Parse_Filter_Ack
        (Packet, Header, Codec.Unsuback, Id, Reason, Summary, Stat);
   end Parse_Unsuback;

   procedure Parse_Disconnect
     (Packet : Byte_Array; Header : Natural; Reason : out Byte;
      Summary : out Property_Summary; Stat : out Codec_Status)
   is
      Next : Natural;
      Len : constant Natural := Packet'Length - Header;
   begin
      Reason := 0;
      Summary := (others => <>);
      if Len = 0 then
         Stat := Ok;
         return;
      end if;
      Reason := At_Pos (Packet, Header);
      if Reason < 16#80#
        and then Reason not in 16#00# | 16#04# | 16#10# | 16#11# | 16#18#
      then
         Stat := Malformed;
         return;
      end if;
      if Len = 1 then
         Stat := Ok;
         return;
      end if;
      Properties_At (Packet, Header + 1, Codec.Disconnect_Packet, Next,
                     Summary, Stat);
      if Stat = Ok and then Next /= Packet'Length then
         Stat := Malformed;
      end if;
   end Parse_Disconnect;
   procedure Build_Disconnect
     (Output : in out Byte_Array; Length : out Natural;
      Stat : out Codec_Status) is
   begin
      Codec.Build_Empty (Output, Disconnect_Packet, Length, Stat);
   end Build_Disconnect;
end Keel.Net.MQTT.V5;
