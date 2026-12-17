--  SPDX-License-Identifier: Apache-2.0
--  Keel.CBOR (experimental): a decoder and an encoder for the Concise
--  Binary Object Representation, RFC 8949, in SPARK and proved free of
--  run-time errors. The decoder reads untrusted input one data item
--  at a time (a pull parser) and never indexes outside it.
--
--  The subset, as section 9.4 of docs/design/iot-networking.md asks
--  to be decided:
--  - every major type (RFC 8949 section 3.1): unsigned and negative
--    integers to 64 bits, byte and text strings, arrays, maps, tags,
--    and the simple values and floats of major type 7;
--  - definite lengths only: an indefinite-length item (additional
--    information 31, section 3.2) is Not_Supported, and a "break"
--    outside one is Malformed;
--  - additional information 28 to 30 is Malformed (section 3);
--  - a text string must be UTF-8 (RFC 3629), or Invalid_Text;
--  - nesting deeper than Max_Depth arrays and maps is Too_Deep;
--  - floats come and go as their IEEE 754 bits: converting them to a
--    float type is left to the caller.
--  Map keys are not checked for duplicates (section 5.6 leaves that
--  to the application). The encoder writes preferred serialization
--  (section 4.1): every argument in its shortest form.
with Interfaces; use Interfaces;
with Keel.Net;

package Keel.CBOR
  with Pure, SPARK_Mode
is
   subtype Byte is Keel.Net.Byte;
   subtype Byte_Array is Keel.Net.Byte_Array;

   --  The deepest nesting of arrays and maps the decoder follows
   Max_Depth : constant := 16;

   type Item_Kind is
     (Unsigned_Int,      --  Value
      Negative_Int,      --  -1 - Value
      Byte_String,       --  Value bytes from First
      Text_String,       --  Value bytes of UTF-8 from First
      Array_Head,        --  Value items follow
      Map_Head,          --  Value pairs follow
      Tag_Head,          --  tag number Value; its item follows
      False_Value,
      True_Value,
      Null_Value,
      Undefined_Value,
      Simple_Value,      --  simple value Value (0 .. 19, 32 .. 255)
      Float_16,          --  Value holds the bits
      Float_32,
      Float_64);

   subtype String_Kind is Item_Kind range Byte_String .. Text_String;
   subtype Float_Kind is Item_Kind range Float_16 .. Float_64;

   type Item is record
      Kind  : Item_Kind := Null_Value;
      Value : Unsigned_64 := 0;
      First : Natural := 0;    --  strings: index of the first byte
   end record;

   type Decode_Status is
     (Ok,
      End_Of_Input,     --  every item was read
      Truncated,        --  the input ends inside an item
      Malformed,        --  not well-formed CBOR
      Not_Supported,    --  indefinite length
      Too_Deep,         --  more than Max_Depth arrays and maps
      Invalid_Text);    --  a text string that is not UTF-8

   --  RFC 3629's UTF-8, with no overlong forms and no surrogates
   function Valid_UTF_8 (S : Byte_Array) return Boolean;

   ----------------------------------------------------------------
   --  Decoding
   ----------------------------------------------------------------

   type Decoder is private;

   function Valid (D : Decoder) return Boolean;
   --  Bytes read, from Input'First
   function Position_Of (D : Decoder) return Natural;
   --  Arrays and maps open
   function Depth_Of (D : Decoder) return Natural
     with Post => Depth_Of'Result <= Max_Depth;
   --  No array, map or tag left open: the items read so far are whole
   function Complete (D : Decoder) return Boolean;

   procedure Start (D : out Decoder)
     with Post => Valid (D) and then Position_Of (D) = 0
                  and then Depth_Of (D) = 0 and then Complete (D);

   --  Read the next data item. A string's bytes stay in Input, from
   --  Got.First, Got.Value of them. Every Ok moves the position on.
   procedure Next
     (D : in out Decoder; Input : Byte_Array;
      Got : out Item; Stat : out Decode_Status)
     with
       Pre  => Valid (D) and then Position_Of (D) <= Input'Length,
       Post => Valid (D) and then Position_Of (D) <= Input'Length
         and then (if Stat = Ok
                   then Position_Of (D) > Position_Of (D'Old)
                   else Position_Of (D) = Position_Of (D'Old))
         and then (if Stat = Ok and then Got.Kind in String_Kind
                   then Got.First >= Input'First
                        and then Unsigned_64 (Got.First - Input'First)
                                 + Got.Value
                                 <= Unsigned_64 (Input'Length));

   --  Read the next data item whole: an array or map with everything
   --  in it, a tag with its item
   procedure Skip
     (D : in out Decoder; Input : Byte_Array; Stat : out Decode_Status)
     with
       Pre  => Valid (D) and then Position_Of (D) <= Input'Length,
       Post => Valid (D) and then Position_Of (D) <= Input'Length;

   --  Every byte read and every item whole
   function Finished (D : Decoder; Input : Byte_Array) return Boolean is
     (Complete (D) and then Position_Of (D) = Input'Length);

   ----------------------------------------------------------------
   --  Encoding
   ----------------------------------------------------------------

   --  Writes into an Output the caller passes to every call. A Put
   --  that does not fit writes nothing and sets Overflowed, and every
   --  later Put then writes nothing.
   type Encoder is private;

   function Length_Of (E : Encoder) return Natural;
   function Overflowed (E : Encoder) return Boolean;

   procedure Start (E : out Encoder)
     with Post => Length_Of (E) = 0 and then not Overflowed (E);

   procedure Put_Unsigned
     (E : in out Encoder; Output : in out Byte_Array; Value : Unsigned_64)
     with Pre  => Length_Of (E) <= Output'Length,
          Post => Length_Of (E) <= Output'Length;
   --  -1 - N
   procedure Put_Negative
     (E : in out Encoder; Output : in out Byte_Array; N : Unsigned_64)
     with Pre  => Length_Of (E) <= Output'Length,
          Post => Length_Of (E) <= Output'Length;
   procedure Put_Integer
     (E : in out Encoder; Output : in out Byte_Array;
      Value : Long_Long_Integer)
     with Pre  => Length_Of (E) <= Output'Length,
          Post => Length_Of (E) <= Output'Length;
   procedure Put_Bytes
     (E : in out Encoder; Output : in out Byte_Array; Data : Byte_Array)
     with Pre  => Length_Of (E) <= Output'Length,
          Post => Length_Of (E) <= Output'Length;
   --  Text must be UTF-8 (ASCII is)
   procedure Put_Text
     (E : in out Encoder; Output : in out Byte_Array; Text : String)
     with Pre  => Length_Of (E) <= Output'Length,
          Post => Length_Of (E) <= Output'Length;
   procedure Put_Array_Head
     (E : in out Encoder; Output : in out Byte_Array; Count : Unsigned_64)
     with Pre  => Length_Of (E) <= Output'Length,
          Post => Length_Of (E) <= Output'Length;
   procedure Put_Map_Head
     (E : in out Encoder; Output : in out Byte_Array; Pairs : Unsigned_64)
     with Pre  => Length_Of (E) <= Output'Length,
          Post => Length_Of (E) <= Output'Length;
   procedure Put_Tag
     (E : in out Encoder; Output : in out Byte_Array; Tag : Unsigned_64)
     with Pre  => Length_Of (E) <= Output'Length,
          Post => Length_Of (E) <= Output'Length;
   procedure Put_Boolean
     (E : in out Encoder; Output : in out Byte_Array; Value : Boolean)
     with Pre  => Length_Of (E) <= Output'Length,
          Post => Length_Of (E) <= Output'Length;
   procedure Put_Null (E : in out Encoder; Output : in out Byte_Array)
     with Pre  => Length_Of (E) <= Output'Length,
          Post => Length_Of (E) <= Output'Length;
   procedure Put_Undefined (E : in out Encoder; Output : in out Byte_Array)
     with Pre  => Length_Of (E) <= Output'Length,
          Post => Length_Of (E) <= Output'Length;
   --  Simple values 24 .. 31 are reserved (RFC 8949 section 3.3)
   procedure Put_Simple
     (E : in out Encoder; Output : in out Byte_Array; Value : Byte)
     with Pre  => Length_Of (E) <= Output'Length
                  and then Value not in 24 .. 31,
          Post => Length_Of (E) <= Output'Length;
   procedure Put_Float
     (E : in out Encoder; Output : in out Byte_Array;
      Kind : Float_Kind; Bits : Unsigned_64)
     with Pre  => Length_Of (E) <= Output'Length
                  and then (case Kind is
                              when Float_16 => Bits <= 16#FFFF#,
                              when Float_32 => Bits <= 16#FFFF_FFFF#,
                              when Float_64 => True),
          Post => Length_Of (E) <= Output'Length;

private
   type Count_Stack is array (1 .. Max_Depth) of Unsigned_64;

   type Decoder is record
      Position  : Natural := 0;
      Level     : Natural range 0 .. Max_Depth := 0;
      Remaining : Count_Stack := [others => 0];
      After_Tag : Boolean := False;
   end record;

   function Valid (D : Decoder) return Boolean is
     (for all I in 1 .. D.Level => D.Remaining (I) > 0);
   function Position_Of (D : Decoder) return Natural is (D.Position);
   function Depth_Of (D : Decoder) return Natural is (D.Level);
   function Complete (D : Decoder) return Boolean is
     (D.Level = 0 and then not D.After_Tag);

   type Encoder is record
      Position : Natural := 0;
      Overflow : Boolean := False;
   end record;

   function Length_Of (E : Encoder) return Natural is (E.Position);
   function Overflowed (E : Encoder) return Boolean is (E.Overflow);
end Keel.CBOR;
