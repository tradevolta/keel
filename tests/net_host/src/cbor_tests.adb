--  SPDX-License-Identifier: Apache-2.0
--  Keel.CBOR against RFC 8949: every example of Appendix A (Table 6),
--  printed back in diagnostic notation (section 8) and encoded again,
--  then malformed input, depth, the encoder's overflow, and random
--  bytes (a small fuzz run with every contract checked).
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Unchecked_Conversion;
with Ada.Numerics.Discrete_Random;
with Interfaces;            use Interfaces;
with Keel.CBOR;             use Keel.CBOR;
with Keel.Net;
with Checks;                use Checks;

package body Cbor_Tests is
   use type Keel.Net.Byte_Array;

   function Hex (S : String) return Byte_Array is
      R : Byte_Array (0 .. S'Length / 2 - 1);
      function Digit (C : Character) return Byte is
        (case C is
            when '0' .. '9' => Character'Pos (C) - Character'Pos ('0'),
            when others     => Character'Pos (C) - Character'Pos ('a') + 10);
   begin
      for K in R'Range loop
         R (K) := Digit (S (S'First + 2 * K)) * 16
                  + Digit (S (S'First + 2 * K + 1));
      end loop;
      return R;
   end Hex;

   Hex_Digit : constant String := "0123456789abcdef";

   function Img (V : Unsigned_64) return String is
      S : constant String := Unsigned_64'Image (V);
   begin
      return S (S'First + 1 .. S'Last);
   end Img;

   function Hex4 (V : Natural) return String is
     [Hex_Digit (V / 4096 mod 16 + 1), Hex_Digit (V / 256 mod 16 + 1),
      Hex_Digit (V / 16 mod 16 + 1), Hex_Digit (V mod 16 + 1)];

   function Hex_Of (S : Byte_Array) return String is
      R : Unbounded_String;
   begin
      for B of S loop
         Append (R, Hex_Digit (Natural (B / 16) + 1));
         Append (R, Hex_Digit (Natural (B mod 16) + 1));
      end loop;
      return To_String (R);
   end Hex_Of;

   --  Diagnostic notation for a UTF-8 string, ASCII-only as Appendix A
   function Quote (S : Byte_Array) return String is
      R : Unbounded_String := To_Unbounded_String ("""");
      I : Natural := S'First;
      CP, N : Natural;
   begin
      while I <= S'Last loop
         if S (I) < 16#80# then
            CP := Natural (S (I)); N := 1;
         elsif S (I) < 16#E0# then
            CP := Natural (S (I) and 16#1F#); N := 2;
         elsif S (I) < 16#F0# then
            CP := Natural (S (I) and 16#0F#); N := 3;
         else
            CP := Natural (S (I) and 16#07#); N := 4;
         end if;
         for K in 1 .. N - 1 loop
            CP := CP * 64 + Natural (S (I + K) and 16#3F#);
         end loop;
         I := I + N;
         if CP = 34 or else CP = 92 then
            Append (R, '\' & Character'Val (CP));
         elsif CP in 32 .. 126 then
            Append (R, Character'Val (CP));
         elsif CP <= 16#FFFF# then
            Append (R, "\u" & Hex4 (CP));
         else
            Append (R, "\u" & Hex4 (16#D800# + (CP - 16#10000#) / 1024)
                    & "\u" & Hex4 (16#DC00# + (CP - 16#10000#) mod 1024));
         end if;
      end loop;
      Append (R, '"');
      return To_String (R);
   end Quote;

   --  One data item in diagnostic notation; floats print as "float"
   --  and are checked by value in Float_Examples
   function Diag (D : in out Decoder; Input : Byte_Array) return String is
      G : Item;
      St : Decode_Status;
      R : Unbounded_String;
   begin
      Next (D, Input, G, St);
      if St /= Ok then
         return "!" & St'Image;
      end if;
      case G.Kind is
         when Unsigned_Int => return Img (G.Value);
         when Negative_Int =>
            return (if G.Value = Unsigned_64'Last
                    then "-18446744073709551616"
                    else "-" & Img (G.Value + 1));
         when Byte_String =>
            return "h'" & Hex_Of (Input (G.First .. G.First
                                  + Natural (G.Value) - 1)) & "'";
         when Text_String =>
            return Quote (Input (G.First .. G.First + Natural (G.Value) - 1));
         when Array_Head | Map_Head =>
            Append (R, (if G.Kind = Array_Head then "[" else "{"));
            for K in 1 .. G.Value loop
               Append (R, Diag (D, Input));
               if G.Kind = Map_Head then
                  Append (R, ": ");
                  Append (R, Diag (D, Input));
               end if;
               if K < G.Value then
                  Append (R, ", ");
               end if;
            end loop;
            Append (R, (if G.Kind = Array_Head then "]" else "}"));
            return To_String (R);
         when Tag_Head =>
            Append (R, Img (G.Value) & "(");
            Append (R, Diag (D, Input));
            return To_String (R) & ")";
         when False_Value => return "false";
         when True_Value => return "true";
         when Null_Value => return "null";
         when Undefined_Value => return "undefined";
         when Simple_Value => return "simple(" & Img (G.Value) & ")";
         when Float_Kind => return "float";
      end case;
   end Diag;

   function To_Text (S : Byte_Array) return String is
      R : String (1 .. S'Length);
   begin
      for K in R'Range loop
         R (K) := Character'Val (S (S'First + K - 1));
      end loop;
      return R;
   end To_Text;

   --  Decode every item and encode it again with the encoder
   function Round_Trip (Input : Byte_Array) return Boolean is
      D : Decoder;
      E : Encoder;
      G : Item;
      St : Decode_Status;
      Output : Byte_Array (0 .. Input'Length + 15) := [others => 0];
   begin
      Start (D);
      Start (E);
      loop
         Next (D, Input, G, St);
         exit when St /= Ok;
         case G.Kind is
            when Unsigned_Int => Put_Unsigned (E, Output, G.Value);
            when Negative_Int => Put_Negative (E, Output, G.Value);
            when Byte_String =>
               Put_Bytes (E, Output,
                          Input (G.First .. G.First + Natural (G.Value) - 1));
            when Text_String =>
               Put_Text (E, Output, To_Text
                         (Input (G.First .. G.First + Natural (G.Value) - 1)));
            when Array_Head => Put_Array_Head (E, Output, G.Value);
            when Map_Head => Put_Map_Head (E, Output, G.Value);
            when Tag_Head => Put_Tag (E, Output, G.Value);
            when False_Value | True_Value =>
               Put_Boolean (E, Output, G.Kind = True_Value);
            when Null_Value => Put_Null (E, Output);
            when Undefined_Value => Put_Undefined (E, Output);
            when Simple_Value => Put_Simple (E, Output, Byte (G.Value));
            when Float_Kind => Put_Float (E, Output, G.Kind, G.Value);
         end case;
      end loop;
      return St = End_Of_Input and then not Overflowed (E)
        and then Output (0 .. Length_Of (E) - 1) = Input;
   end Round_Trip;

   procedure Example (Expected, Encoded : String) is
      Input : constant Byte_Array := Hex (Encoded);
      D : Decoder;
   begin
      Start (D);
      declare
         Got : constant String := Diag (D, Input);
      begin
         Check ("cbor A: " & Expected & " decodes",
                Got = Expected and then Finished (D, Input));
      end;
      Check ("cbor A: " & Expected & " encodes", Round_Trip (Input));
   end Example;

   --  Appendix A, Table 6: the definite-length examples. The bignums
   --  show as their tagged byte strings, as the note above the table
   --  explains; floats are checked in Float_Examples.
   procedure Appendix_A is
   begin
      Example ("0", "00");
      Example ("1", "01");
      Example ("10", "0a");
      Example ("23", "17");
      Example ("24", "1818");
      Example ("25", "1819");
      Example ("100", "1864");
      Example ("1000", "1903e8");
      Example ("1000000", "1a000f4240");
      Example ("1000000000000", "1b000000e8d4a51000");
      Example ("18446744073709551615", "1bffffffffffffffff");
      Example ("2(h'010000000000000000')", "c249010000000000000000");
      Example ("-18446744073709551616", "3bffffffffffffffff");
      Example ("3(h'010000000000000000')", "c349010000000000000000");
      Example ("-1", "20");
      Example ("-10", "29");
      Example ("-100", "3863");
      Example ("-1000", "3903e7");
      Example ("false", "f4");
      Example ("true", "f5");
      Example ("null", "f6");
      Example ("undefined", "f7");
      Example ("simple(16)", "f0");
      Example ("simple(255)", "f8ff");
      Example ("0(""2013-03-21T20:04:00Z"")",
               "c074323031332d30332d32315432303a30343a30305a");
      Example ("1(1363896240)", "c11a514b67b0");
      Example ("1(float)", "c1fb41d452d9ec200000");
      Example ("23(h'01020304')", "d74401020304");
      Example ("24(h'6449455446')", "d818456449455446");
      Example ("32(""http://www.example.com"")",
               "d82076687474703a2f2f7777772e6578616d706c652e636f6d");
      Example ("h''", "40");
      Example ("h'01020304'", "4401020304");
      Example ("""""", "60");
      Example ("""a""", "6161");
      Example ("""IETF""", "6449455446");
      Example ("""\""\\""", "62225c");
      Example ("""\u00fc""", "62c3bc");
      Example ("""\u6c34""", "63e6b0b4");
      Example ("""\ud800\udd51""", "64f0908591");
      Example ("[]", "80");
      Example ("[1, 2, 3]", "83010203");
      Example ("[1, [2, 3], [4, 5]]", "8301820203820405");
      Example ("[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, "
               & "17, 18, 19, 20, 21, 22, 23, 24, 25]",
               "98190102030405060708090a0b0c0d0e0f101112131415161718181819");
      Example ("{}", "a0");
      Example ("{1: 2, 3: 4}", "a201020304");
      Example ("{""a"": 1, ""b"": [2, 3]}", "a26161016162820203");
      Example ("[""a"", {""b"": ""c""}]", "826161a161626163");
      Example ("{""a"": ""A"", ""b"": ""B"", ""c"": ""C"", ""d"": ""D"", "
               & """e"": ""E""}",
               "a56161614161626142616361436164614461656145");
   end Appendix_A;

   --  The indefinite-length examples of Table 6: outside the subset
   procedure Indefinite is
      procedure One (Encoded : String) is
         Input : constant Byte_Array := Hex (Encoded);
         D : Decoder;
         St : Decode_Status;
      begin
         Start (D);
         Skip (D, Input, St);
         Check ("cbor A: " & Encoded & " is Not_Supported",
                St = Not_Supported);
      end One;
   begin
      One ("5f42010243030405ff");
      One ("7f657374726561646d696e67ff");
      One ("9fff");
      One ("9f018202039f0405ffff");
      One ("9f01820203820405ff");
      One ("83018202039f0405ff");
      One ("83019f0203ff820405");
      One ("9f0102030405060708090a0b0c0d0e0f101112131415161718181819ff");
      One ("bf61610161629f0203ffff");
      One ("826161bf61626163ff");
      One ("bf6346756ef563416d7421ff");
   end Indefinite;

   type Float_Class is (Finite, Plus_Infinity, Minus_Infinity, Not_A_Number);

   function To_32 is new Ada.Unchecked_Conversion (Unsigned_32, Float);
   function To_64 is new Ada.Unchecked_Conversion (Unsigned_64, Long_Float);

   --  The value of float bits: half precision as RFC 8949 Appendix D
   procedure Value_Of
     (G : Item; Class : out Float_Class; Value : out Long_Float)
   is
      Exp, Mant : Unsigned_64;
      Negative : Boolean;
   begin
      case Float_Kind (G.Kind) is
         when Float_16 =>
            Exp := Shift_Right (G.Value, 10) and 16#1F#;
            Mant := G.Value and 16#3FF#;
            Negative := (G.Value and 16#8000#) /= 0;
            if Exp = 31 then
               Class := (if Mant /= 0 then Not_A_Number
                         elsif Negative then Minus_Infinity
                         else Plus_Infinity);
               Value := 0.0;
               return;
            elsif Exp = 0 then
               Value := Long_Float (Mant) * 2.0 ** (-24);
            else
               Value := (Long_Float (Mant) + 1024.0)
                        * 2.0 ** (Integer (Exp) - 25);
            end if;
         when Float_32 =>
            Exp := Shift_Right (G.Value, 23) and 16#FF#;
            Mant := G.Value and 16#7F_FFFF#;
            Negative := (G.Value and 16#8000_0000#) /= 0;
            if Exp = 16#FF# then
               Class := (if Mant /= 0 then Not_A_Number
                         elsif Negative then Minus_Infinity
                         else Plus_Infinity);
               Value := 0.0;
               return;
            end if;
            Value := abs Long_Float (To_32 (Unsigned_32 (G.Value)));
         when Float_64 =>
            Exp := Shift_Right (G.Value, 52) and 16#7FF#;
            Mant := G.Value and 16#F_FFFF_FFFF_FFFF#;
            Negative := (G.Value and 16#8000_0000_0000_0000#) /= 0;
            if Exp = 16#7FF# then
               Class := (if Mant /= 0 then Not_A_Number
                         elsif Negative then Minus_Infinity
                         else Plus_Infinity);
               Value := 0.0;
               return;
            end if;
            Value := abs To_64 (G.Value);
      end case;
      Class := Finite;
      Value := (if Negative then -Value else Value);
   end Value_Of;

   procedure Float_Example
     (Expected : Long_Float; Encoded : String;
      Class : Float_Class := Finite; Negative_Zero : Boolean := False)
   is
      Input : constant Byte_Array := Hex (Encoded);
      D : Decoder;
      G : Item;
      St : Decode_Status;
      C : Float_Class;
      V : Long_Float;
   begin
      Start (D);
      if Input (0) in 16#C0# .. 16#DB# then
         Next (D, Input, G, St);         --  the tag of 1(1363896240.5)
      end if;
      Next (D, Input, G, St);
      if St /= Ok or else G.Kind not in Float_Kind then
         Check ("cbor A: float " & Encoded, False);
         return;
      end if;
      Value_Of (G, C, V);
      Check ("cbor A: float " & Encoded,
             Finished (D, Input) and then C = Class
             and then (C /= Finite
                       or else abs (V - Expected)
                               <= abs Expected * 1.0E-15)
             and then (not Negative_Zero
                       or else (G.Value and 16#8000#) /= 0)
             and then Round_Trip (Input));
   end Float_Example;

   procedure Float_Examples is
   begin
      Float_Example (0.0, "f90000");
      Float_Example (0.0, "f98000", Negative_Zero => True);
      Float_Example (1.0, "f93c00");
      Float_Example (1.1, "fb3ff199999999999a");
      Float_Example (1.5, "f93e00");
      Float_Example (65504.0, "f97bff");
      Float_Example (100000.0, "fa47c35000");
      Float_Example (3.4028234663852886E+38, "fa7f7fffff");
      Float_Example (1.0E+300, "fb7e37e43c8800759c");
      Float_Example (5.960464477539063E-8, "f90001");
      Float_Example (0.00006103515625, "f90400");
      Float_Example (-4.0, "f9c400");
      Float_Example (-4.1, "fbc010666666666666");
      Float_Example (0.0, "f97c00", Plus_Infinity);
      Float_Example (0.0, "f97e00", Not_A_Number);
      Float_Example (0.0, "f9fc00", Minus_Infinity);
      Float_Example (0.0, "fa7f800000", Plus_Infinity);
      Float_Example (0.0, "fa7fc00000", Not_A_Number);
      Float_Example (0.0, "faff800000", Minus_Infinity);
      Float_Example (0.0, "fb7ff0000000000000", Plus_Infinity);
      Float_Example (0.0, "fb7ff8000000000000", Not_A_Number);
      Float_Example (0.0, "fbfff0000000000000", Minus_Infinity);
      Float_Example (1363896240.5, "c1fb41d452d9ec200000");
   end Float_Examples;

   function Status_Of (Encoded : String) return Decode_Status is
      Input : constant Byte_Array := Hex (Encoded);
      D : Decoder;
      St : Decode_Status;
   begin
      Start (D);
      Skip (D, Input, St);
      return St;
   end Status_Of;

   procedure Bad_Input is
   begin
      Check ("cbor: additional information 28 is Malformed",
             Status_Of ("1c") = Malformed);
      Check ("cbor: a lone break is Malformed", Status_Of ("ff") = Malformed);
      Check ("cbor: indefinite tag is Malformed", Status_Of ("df") = Malformed);
      Check ("cbor: a missing argument is Truncated",
             Status_Of ("1903") = Truncated);
      Check ("cbor: simple(23) in two bytes is Malformed",
             Status_Of ("f817") = Malformed);
      Check ("cbor: a short string is Truncated",
             Status_Of ("62c3") = Truncated);
      Check ("cbor: an array short of items is Truncated",
             Status_Of ("830102") = Truncated);
      Check ("cbor: a tag with no item is Truncated",
             Status_Of ("c0") = Truncated);
      Check ("cbor: a huge count is Truncated, not trusted",
             Status_Of ("9bffffffffffffffff00") = Truncated);
      Check ("cbor: a huge string length is Truncated",
             Status_Of ("5b7fffffffffffffff00") = Truncated);
      Check ("cbor: bad UTF-8 is Invalid_Text", Status_Of ("61ff") = Invalid_Text);
      Check ("cbor: overlong UTF-8 is Invalid_Text",
             Status_Of ("62c080") = Invalid_Text);
      Check ("cbor: a UTF-16 surrogate is Invalid_Text",
             Status_Of ("63eda080") = Invalid_Text);
      Check ("cbor: beyond U+10FFFF is Invalid_Text",
             Status_Of ("64f4908080") = Invalid_Text);
      Check ("cbor: empty input is End_Of_Input", Status_Of ("") = End_Of_Input);
      Check ("cbor: 16 levels decode",
             Status_Of ("81818181818181818181818181818181" & "00") = Ok);
      Check ("cbor: 17 levels are Too_Deep",
             Status_Of ("8181818181818181818181818181818181" & "00")
             = Too_Deep);
   end Bad_Input;

   procedure Skipping is
      Input : constant Byte_Array := Hex ("8301820203820405" & "c11a514b67b0");
      D : Decoder;
      St : Decode_Status;
   begin
      Start (D);
      Skip (D, Input, St);
      Check ("cbor: skip one nested array",
             St = Ok and then Position_Of (D) = 8 and then Complete (D));
      Skip (D, Input, St);
      Check ("cbor: skip a tagged item",
             St = Ok and then Finished (D, Input));
      Skip (D, Input, St);
      Check ("cbor: then End_Of_Input", St = End_Of_Input);
   end Skipping;

   procedure Overflow is
      Output : Byte_Array (0 .. 2) := [others => 0];
      E : Encoder;
   begin
      Start (E);
      Put_Unsigned (E, Output, 1000);
      Check ("cbor: 1000 fits three bytes", Length_Of (E) = 3
             and then Output = Hex ("1903e8") and then not Overflowed (E));
      Start (E);
      Put_Unsigned (E, Output, 1);
      Put_Unsigned (E, Output, 1_000_000);
      Check ("cbor: a Put that does not fit writes nothing",
             Overflowed (E) and then Length_Of (E) = 1);
      Put_Unsigned (E, Output, 2);
      Check ("cbor: and nothing after it",
             Overflowed (E) and then Length_Of (E) = 1);
      Start (E);
      Put_Text (E, Output, "abc");
      Check ("cbor: text with its head must fit whole",
             Overflowed (E) and then Length_Of (E) = 0);
      Start (E);
      Put_Integer (E, Output, Long_Long_Integer'First);
      Check ("cbor: the most negative integer is handled",
             Overflowed (E));
   end Overflow;

   --  Random bytes, with every contract checked (-gnata): the decoder
   --  must end with a status, never an exception
   procedure Fuzz is
      package Random_Bytes is new Ada.Numerics.Discrete_Random (Byte);
      package Random_Lengths is new Ada.Numerics.Discrete_Random (Natural);
      Gen : Random_Bytes.Generator;
      Len : Random_Lengths.Generator;
      Runs : constant := 20_000;
      Ended : Natural := 0;
   begin
      Random_Bytes.Reset (Gen, 8949);
      Random_Lengths.Reset (Len, 8949);
      for Run in 1 .. Runs loop
         declare
            Input : Byte_Array (0 .. Random_Lengths.Random (Len) mod 40);
            D : Decoder;
            G : Item;
            St : Decode_Status;
         begin
            for B of Input loop
               B := Random_Bytes.Random (Gen);
               --  Bias towards small heads so nesting happens
               if B / 32 in 4 .. 5 then
                  B := B / 32 * 32 + B mod 4;
               end if;
            end loop;
            Start (D);
            loop
               Next (D, Input, G, St);
               exit when St /= Ok;
               if G.Kind in String_Kind then
                  pragma Assert
                    (G.First + Natural (G.Value) - 1 <= Input'Last);
               end if;
            end loop;
            Ended := Ended + 1;
         end;
      end loop;
      Check ("cbor: 20000 random inputs end with a status", Ended = Runs);
   end Fuzz;

   procedure Run is
   begin
      Appendix_A;
      Indefinite;
      Float_Examples;
      Bad_Input;
      Skipping;
      Overflow;
      Fuzz;
   end Run;
end Cbor_Tests;
