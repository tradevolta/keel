--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.Coprocessor_Frames (experimental): the coprocessor link
--  frame of docs/design/iot-networking.md section 8.3, in SPARK and
--  proved. All multi-byte integers are little-endian. The CRC is
--  CRC-16/CCITT-FALSE (polynomial 0x1021, initial value 0xFFFF, no
--  reflection, no final XOR) over bytes 1 .. 9+Length. UART COBS
--  (decision 5) is here too; SPI sends the frame unencoded
--  (decision 6).
with Interfaces; use Interfaces;

package Keel.Net.Coprocessor_Frames
  with Pure, SPARK_Mode
is
   SOF            : constant Byte := 16#A5#;
   Protocol_Version : constant Byte := 1;

   Header_Size : constant := 10;
   CRC_Size    : constant := 2;
   Overhead    : constant := Header_Size + CRC_Size;

   --  Compile-time bound both sides agree in Hello, and the Ada
   --  buffer size (section 8.3)
   Max_Frame   : constant := 256;
   Max_Payload : constant := Max_Frame - Overhead;

   subtype Frame_Length is Natural range Overhead .. Max_Frame;
   subtype Payload_Length is Natural range 0 .. Max_Payload;
   subtype Frame_Index is Natural range 0 .. Max_Frame - 1;

   type Frame_Buffer is array (Frame_Index) of Byte;
   type Payload_Buffer is array (0 .. Max_Payload - 1) of Byte;

   type Frame_Type is (Request, Response, Event, Ack, Nak);

   type Frame is record
      Kind    : Frame_Type := Request;
      Seq     : Unsigned_16 := 0;
      Command : Unsigned_16 := 0;
      Length  : Payload_Length := 0;
      Payload : Payload_Buffer := [others => 0];
   end record;

   type Decode_Status is
     (Ok,
      Need_More,     --  Input ends inside a candidate frame
      Bad_SOF,       --  no start byte in Input
      Bad_Version,
      Bad_Flags,
      Bad_Type,
      Bad_Length,
      Bad_CRC);

   function Type_Code (T : Frame_Type) return Byte is
     (case T is
         when Request  => 1,
         when Response => 2,
         when Event    => 3,
         when Ack      => 4,
         when Nak      => 5);

   function Type_Of (Code : Byte) return Frame_Type
     with Pre => Code in 1 .. 5;

   function Valid_Type (Code : Byte) return Boolean is (Code in 1 .. 5);

   function Frame_Size (Length : Payload_Length) return Frame_Length is
     (Overhead + Length)
     with Post => Frame_Size'Result = Overhead + Length;

   --  CRC-16/CCITT-FALSE, one bit then one byte, then a slice
   function CRC_Step_Bit (CRC : Unsigned_16) return Unsigned_16 is
     (if (CRC and 16#8000#) /= 0 then
         Shift_Left (CRC, 1) xor 16#1021#
      else
         Shift_Left (CRC, 1));

   function CRC_Bits (CRC : Unsigned_16; N : Natural) return Unsigned_16 is
     (if N = 0 then CRC else CRC_Bits (CRC_Step_Bit (CRC), N - 1))
     with Pre => N <= 8, Subprogram_Variant => (Decreases => N);

   function CRC_Step (CRC : Unsigned_16; B : Byte) return Unsigned_16 is
     (CRC_Bits (CRC xor Shift_Left (Unsigned_16 (B), 8), 8));

   function CRC_Of (Data : Byte_Array) return Unsigned_16
     with Pre => Data'Length <= Max_Frame;

   --  Encode F into Output (indexed from 0). Length is the frame
   --  size. No_Resources: Output is shorter than Frame_Size.
   procedure Encode
     (F : Frame; Output : out Byte_Array; Length : out Natural;
      Stat : out Keel.Net.Net_Status)
     with Pre  => Output'First = 0,
          Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0)
                  and then (if Stat = Ok then
                               Length = Frame_Size (F.Length));

   --  Decode one frame from Input (indexed from 0). Consumed is how
   --  far the decoder moved: past a good frame, past a dropped one
   --  so the next SOF can be hunted, or 0 when more bytes are needed.
   --  The decoder always makes progress or asks for more input.
   procedure Decode
     (Input : Byte_Array; F : out Frame; Consumed : out Natural;
      Stat : out Decode_Status)
     with Pre  => Input'First = 0,
          Post => Consumed <= Input'Length
                  and then (if Stat = Need_More then Consumed = 0)
                  and then (if Stat = Ok then
                               Consumed >= Overhead
                               and then F.Length <= Max_Payload)
                  and then (if Stat not in Ok | Need_More then
                               Consumed >= 1 or else Input'Length = 0);

   --  COBS (Cheshire and Baker, 1999): encoded size is at most
   --  Input'Length + Input'Length/254 + 1, plus the trailing 0
   function COBS_Max_Encoded (N : Natural) return Natural is
     (N + N / 254 + 2)
     with Pre => N <= Max_Frame;

   procedure COBS_Encode
     (Input : Byte_Array; Output : out Byte_Array; Length : out Natural;
      Stat : out Keel.Net.Net_Status)
     with Pre  => Input'First = 0 and then Output'First = 0
                  and then Input'Length <= Max_Frame,
          Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0)
                  and then (if Stat = Ok then Length >= 2);

   procedure COBS_Decode
     (Input : Byte_Array; Output : out Byte_Array; Length : out Natural;
      Stat : out Keel.Net.Net_Status)
     with Pre  => Input'First = 0 and then Output'First = 0
                  and then Input'Length <= 1_024,
          Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);
end Keel.Net.Coprocessor_Frames;
