--  SPDX-License-Identifier: Apache-2.0
with Keel.CBOR;

package body Keel.Net.MQTT.Codec
  with SPARK_Mode
is
   function Scale (K : Positive) return Natural is
     (case K is when 1 => 1, when 2 => 128, when 3 => 16_384,
                when others => 2_097_152);

   procedure Parse_Header
     (Input : Byte_Array; Kind : out Packet_Kind; Flags : out Byte;
      Remaining : out Natural; Header : out Natural;
      Stat : out Codec_Status)
   is
      Value : Natural := 0;
      B : Byte;
   begin
      Kind := Reserved_0;
      Flags := 0;
      Remaining := 0;
      Header := 0;
      if Input'Length < 2 then
         Stat := Incomplete;
         return;
      end if;
      Kind := Packet_Kind'Val (Input (Input'First) / 16);
      Flags := Input (Input'First) mod 16;
      --  Table 2.2: the flags each kind must carry
      if Kind in Reserved_0 | Reserved_15
        or else (Kind in Pubrel | Subscribe_Packet | Unsubscribe_Packet
                 and then Flags /= 2)
        or else (Kind not in Publish_Packet | Pubrel | Subscribe_Packet
                               | Unsubscribe_Packet
                 and then Flags /= 0)
      then
         Stat := Malformed;
         return;
      end if;
      --  Section 2.2.3: seven bits a byte, least significant first
      for K in 1 .. 4 loop
         pragma Loop_Invariant (Value < Scale (K));
         if K >= Input'Length then
            Stat := Incomplete;
            return;
         end if;
         B := Input (Input'First + K);
         Value := Value + Natural (B mod 128) * Scale (K);
         if B < 128 then
            if K > 1 and then B = 0 then
               Stat := Malformed;          --  not the shortest form
               return;
            end if;
            Remaining := Value;
            Header := K + 1;
            Stat := Ok;
            return;
         end if;
      end loop;
      Stat := Malformed;
   end Parse_Header;

   function Valid_Text (S : Byte_Array) return Boolean is
     (Keel.CBOR.Valid_UTF_8 (S) and then (for all B of S => B /= 0));

   function To_Bytes (S : String) return Byte_Array
     with Pre  => S'Length <= Max_String,
          Post => To_Bytes'Result'First = 0
                  and then To_Bytes'Result'Length = S'Length
   is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for K in R'Range loop
         R (K) := Character'Pos (S (S'First + K));
      end loop;
      return R;
   end To_Bytes;

   function Valid_Topic_Name (Topic : String) return Boolean is
     (Topic'Length in 1 .. Max_String
      and then (for all C of Topic => C /= '+' and then C /= '#')
      and then Valid_Text (To_Bytes (Topic)));

   function Valid_Topic_Filter (Filter : String) return Boolean is
   begin
      if Filter'Length not in 1 .. Max_String
        or else not Valid_Text (To_Bytes (Filter))
      then
         return False;
      end if;
      for I in Filter'Range loop
         if Filter (I) = '#' then
            --  the last character, alone in its level
            if I /= Filter'Last
              or else (I > Filter'First and then Filter (I - 1) /= '/')
            then
               return False;
            end if;
         elsif Filter (I) = '+' then
            if (I > Filter'First and then Filter (I - 1) /= '/')
              or else (I < Filter'Last and then Filter (I + 1) /= '/')
            then
               return False;
            end if;
         end if;
      end loop;
      return True;
   end Valid_Topic_Filter;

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

   procedure Put_Length
     (Output : in out Byte_Array; Pos : in out Natural; N : Natural)
     with Pre  => N <= Max_Remaining and then Pos <= Output'Length
                  and then Length_Size (N) <= Output'Length - Pos,
          Post => Pos = Pos'Old + Length_Size (N)
   is
      V : Natural := N;
      Size : constant Positive := Length_Size (N);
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
   end Put_Length;

   --  A string with its two-byte length, section 1.5.3
   procedure Put_String
     (Output : in out Byte_Array; Pos : in out Natural; S : String)
     with Pre  => S'Length <= Max_String and then Pos <= Output'Length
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

   --  Room for a packet of Remaining bytes after its fixed header
   function Room (Output : Byte_Array; Remaining : Natural) return Boolean is
     (Remaining <= Max_Remaining
      and then Output'Length >= 1 + Length_Size (Remaining)
      and then Remaining <= Output'Length - 1 - Length_Size (Remaining));

   procedure Build_Connect
     (Output : in out Byte_Array; Client_Id : String;
      Keep_Alive : Unsigned_16; Username : String; Password : Byte_Array;
      Length : out Natural; Stat : out Codec_Status)
   is
      Pos : Natural := 0;
      Remaining : Natural;
      Flags : Byte := 16#02#;                        --  Clean Session
   begin
      Length := 0;
      if Client_Id'Length > Max_String or else Username'Length > Max_String
        or else Password'Length > Max_String
        or else (Username'Length = 0 and then Password'Length > 0)
        or else not Valid_Text (To_Bytes (Client_Id))
        or else not Valid_Text (To_Bytes (Username))
      then
         Stat := Invalid;
         return;
      end if;
      --  Variable header (10 bytes, section 3.1.2), then the payload
      Remaining := 10 + 2 + Client_Id'Length;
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
      Put_Length (Output, Pos, Remaining);
      Put_String (Output, Pos, "MQTT");              --  3.1.2.1
      Put_Byte (Output, Pos, 4);                     --  level 4: 3.1.1
      Put_Byte (Output, Pos, Flags);
      Put_U16 (Output, Pos, Keep_Alive);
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
      if not Valid_Topic_Name (Topic)
        or else (Level = At_Least_Once and then Id = 0)
        or else Payload'Length > Max_Remaining
      then
         Stat := Invalid;
         return;
      end if;
      if Payload'Length > Max_Remaining - 4 - Topic'Length then
         Stat := Invalid;
         return;
      end if;
      Remaining := 2 + Topic'Length + Payload'Length
                   + (if Level = At_Least_Once then 2 else 0);
      if not Room (Output, Remaining) then
         Stat := No_Room;
         return;
      end if;
      Put_Byte (Output, Pos, 16#30#
                + (if Level = At_Least_Once then 2 else 0)
                + (if Retain then 1 else 0));
      Put_Length (Output, Pos, Remaining);
      Put_String (Output, Pos, Topic);
      if Level = At_Least_Once then
         Put_U16 (Output, Pos, Id);
      end if;
      Put_Data (Output, Pos, Payload);
      Length := Pos;
      Stat := Ok;
   end Build_Publish;

   procedure Build_Puback
     (Output : in out Byte_Array; Id : Unsigned_16;
      Length : out Natural; Stat : out Codec_Status)
   is
      Pos : Natural := 0;
   begin
      Length := 0;
      if Id = 0 then
         Stat := Invalid;
         return;
      end if;
      if Output'Length < 4 then
         Stat := No_Room;
         return;
      end if;
      Put_Byte (Output, Pos, 16#40#);
      Put_Byte (Output, Pos, 2);
      Put_U16 (Output, Pos, Id);
      Length := Pos;
      Stat := Ok;
   end Build_Puback;

   procedure Build_Filter_Packet
     (Output : in out Byte_Array; First : Byte; Id : Unsigned_16;
      Filter : String; Extra : Natural; Requested : Byte;
      Length : out Natural; Stat : out Codec_Status)
     with Pre  => Extra <= 1,
          Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0)
   is
      Pos : Natural := 0;
      Remaining : Natural;
   begin
      Length := 0;
      if Id = 0 or else not Valid_Topic_Filter (Filter) then
         Stat := Invalid;
         return;
      end if;
      Remaining := 2 + 2 + Filter'Length + Extra;
      if not Room (Output, Remaining) then
         Stat := No_Room;
         return;
      end if;
      Put_Byte (Output, Pos, First);
      Put_Length (Output, Pos, Remaining);
      Put_U16 (Output, Pos, Id);
      Put_String (Output, Pos, Filter);
      if Extra = 1 then
         Put_Byte (Output, Pos, Requested);
      end if;
      Length := Pos;
      Stat := Ok;
   end Build_Filter_Packet;

   procedure Build_Subscribe
     (Output : in out Byte_Array; Id : Unsigned_16; Filter : String;
      Level : QoS; Length : out Natural; Stat : out Codec_Status) is
   begin
      Build_Filter_Packet (Output, 16#82#, Id, Filter, 1,
                           QoS'Pos (Level), Length, Stat);
   end Build_Subscribe;

   procedure Build_Unsubscribe
     (Output : in out Byte_Array; Id : Unsigned_16; Filter : String;
      Length : out Natural; Stat : out Codec_Status) is
   begin
      Build_Filter_Packet (Output, 16#A2#, Id, Filter, 0, 0, Length, Stat);
   end Build_Unsubscribe;

   procedure Build_Empty
     (Output : in out Byte_Array; Kind : Packet_Kind;
      Length : out Natural; Stat : out Codec_Status)
   is
      Pos : Natural := 0;
   begin
      Length := 0;
      if Output'Length < 2 then
         Stat := No_Room;
         return;
      end if;
      Put_Byte (Output, Pos, Packet_Kind'Pos (Kind) * 16);
      Put_Byte (Output, Pos, 0);
      Length := Pos;
      Stat := Ok;
   end Build_Empty;

   ----------------------------------------------------------------

   function U16 (Packet : Byte_Array; Offset : Natural) return Unsigned_16 is
     (Shift_Left (Unsigned_16 (Packet (Packet'First + Offset)), 8)
      or Unsigned_16 (Packet (Packet'First + Offset + 1)))
     with Pre => Packet'Length >= 2 and then Offset <= Packet'Length - 2;

   procedure Parse_Connack
     (Packet : Byte_Array; Header : Natural;
      Session_Present : out Boolean; Code : out Byte;
      Stat : out Codec_Status) is
   begin
      Session_Present := False;
      Code := 0;
      if Packet'Length - Header /= 2
        or else Packet (Packet'First + Header) > 1  --  [MQTT-3.2.2-1]
      then
         Stat := Malformed;
         return;
      end if;
      Session_Present := Packet (Packet'First + Header) = 1;
      Code := Packet (Packet'First + Header + 1);
      Stat := Ok;
   end Parse_Connack;

   procedure Parse_Publish
     (Packet : Byte_Array; Header : Natural; Flags : Byte;
      Level : out QoS; Retain, Dup : out Boolean; Id : out Unsigned_16;
      Topic_First, Topic_Length : out Natural;
      Payload_First, Payload_Length : out Natural;
      Stat : out Codec_Status)
   is
      Bits : constant Byte := (Flags / 2) mod 4;
      Pos : Natural := Header;          --  offset from Packet'First
      N : Natural;
   begin
      Level := At_Most_Once;
      Retain := (Flags and 1) /= 0;
      Dup := (Flags and 8) /= 0;
      Id := 0;
      Topic_First := Packet'First;
      Topic_Length := 0;
      Payload_First := Packet'First;
      Payload_Length := 0;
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
      if N = 0 or else Packet'Length - Pos < N then
         Stat := Malformed;
         return;
      end if;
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
      Payload_First := Packet'First + Pos;
      Payload_Length := Packet'Length - Pos;
      Stat := Ok;
   end Parse_Publish;

   procedure Parse_Ack
     (Packet : Byte_Array; Header : Natural; Id : out Unsigned_16;
      Stat : out Codec_Status) is
   begin
      Id := 0;
      if Packet'Length - Header /= 2 then
         Stat := Malformed;
         return;
      end if;
      Id := U16 (Packet, Header);
      Stat := (if Id = 0 then Malformed else Ok);
   end Parse_Ack;

   procedure Parse_Suback
     (Packet : Byte_Array; Header : Natural; Id : out Unsigned_16;
      Code : out Byte; Stat : out Codec_Status) is
   begin
      Id := 0;
      Code := 16#80#;
      if Packet'Length - Header /= 3 then
         Stat := Malformed;
         return;
      end if;
      Id := U16 (Packet, Header);
      Code := Packet (Packet'First + Header + 2);
      Stat := (if Id = 0 or else Code not in 0 .. 2 | 16#80#
               then Malformed else Ok);
   end Parse_Suback;
end Keel.Net.MQTT.Codec;
