--  SPDX-License-Identifier: Apache-2.0
--  Keel.Bus.CAN.Bits: a frame as bits on the bus, as a controller
--  sends it (CAN 2.0, Part B, 3.2.1 and 6): the fields in order, the
--  CRC from the specification's shift register, and the stuff bits.
--  No controller needs this; it shows what crosses the wire, and
--  the host tests check it against a logic analyzer's decoder.
package Keel.Bus.CAN.Bits
  with Pure, SPARK_Mode
is
   --  A bit as on the bus: True is recessive, False dominant
   type Bit_Array is array (Positive range <>) of Boolean;

   --  The longest frame: an extended data frame of 8 bytes is 118
   --  bits from SOF to the end of the CRC, at most 29 stuff bits
   --  among them, and 10 bits after
   Max_Bits : constant := 160;
   subtype Frame_Bits is Bit_Array (1 .. Max_Bits);

   type CRC_15 is mod 2**15;

   --  The CRC of Bits, the unstuffed stream from SOF to the end of
   --  the data field: CRC_RG shifted left once a bit, and xored with
   --  4599h when the bit differs from CRC_RG(14)
   function CRC (Bits : Bit_Array) return CRC_15
     with Pre => Bits'Length <= Max_Bits;

   --  SOF, the arbitration and control fields, the data, the CRC
   function Unstuffed_Length (F : Frame) return Positive is
     ((if F.Id.Kind = Standard_Format then 19 else 39)
      + (if F.Remote then 0 else 8 * F.Length) + 15);

   --  F's bits from SOF to the end of the CRC sequence, unstuffed.
   --  Last is 19 + 8 x bytes + 15 for a standard frame, 39 + 8 x
   --  bytes + 15 for an extended one; a remote frame has no bytes.
   procedure Unstuffed (F : Frame; B : out Frame_Bits; Last : out Natural)
     with Post => Last = Unstuffed_Length (F);

   --  The stuffing: after five equal bits in a row the sender adds
   --  the opposite bit, which counts towards the next five (Part B,
   --  6). Last is the stuffed length; at most a stuff bit for each
   --  four bits after the first.
   procedure Stuff
     (Raw : Bit_Array; B : out Frame_Bits; Last : out Natural)
     with Pre  => Raw'First = 1 and then Raw'Length in 1 .. 128,
          Post => Last >= Raw'Length
                  and then Last <= Raw'Length + (Raw'Length - 1) / 4;

   --  F as it crosses the bus: stuffed from SOF to the end of the
   --  CRC, then the CRC delimiter, the ACK slot (dominant if a
   --  receiver acknowledged), the ACK delimiter and the seven bits
   --  of END OF FRAME
   procedure Encode
     (F : Frame; Acked : Boolean; B : out Frame_Bits; Last : out Natural)
     with Post => Last <= Max_Bits;
end Keel.Bus.CAN.Bits;
