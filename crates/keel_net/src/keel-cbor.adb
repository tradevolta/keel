--  SPDX-License-Identifier: Apache-2.0
package body Keel.CBOR
  with SPARK_Mode
is
   --  The continuation bytes of RFC 3629, section 4
   function Tail (B : Byte) return Boolean is (B in 16#80# .. 16#BF#);

   function Valid_UTF_8 (S : Byte_Array) return Boolean is
      K : Natural := 0;      --  offset of the next sequence
      Len : constant Natural := S'Length;
   begin
      while K < Len loop
         pragma Loop_Invariant (K < Len);
         pragma Loop_Variant (Increases => K);
         declare
            B0 : constant Byte := S (S'First + K);
            Need : Natural;
            Second_Low, Second_High : Byte := 16#80#;
         begin
            case B0 is
               when 16#00# .. 16#7F# => Need := 0;
               when 16#C2# .. 16#DF# => Need := 1;
               when 16#E0# => Need := 2; Second_Low := 16#A0#;
               when 16#E1# .. 16#EC# | 16#EE# .. 16#EF# => Need := 2;
               when 16#ED# => Need := 2; Second_High := 16#9F#;
               when 16#F0# => Need := 3; Second_Low := 16#90#;
               when 16#F1# .. 16#F3# => Need := 3;
               when 16#F4# => Need := 3; Second_High := 16#8F#;
               when others => return False;
            end case;
            if Need = 0 then
               K := K + 1;
            else
               if Second_High = 16#80# then
                  Second_High := 16#BF#;
               end if;
               if Len - K - 1 < Need then
                  return False;
               end if;
               if S (S'First + K + 1) not in Second_Low .. Second_High then
                  return False;
               end if;
               for J in 2 .. Need loop
                  if not Tail (S (S'First + K + J)) then
                     return False;
                  end if;
               end loop;
               K := K + 1 + Need;
            end if;
         end;
      end loop;
      return True;
   end Valid_UTF_8;

   procedure Start (D : out Decoder) is
   begin
      D := (Position => 0, Level => 0, Remaining => [others => 0],
            After_Tag => False);
   end Start;

   --  One more item is whole: count it in every array or map it
   --  finishes
   procedure Finish_Item (D : in out Decoder)
     with Pre  => Valid (D),
          Post => Valid (D) and then D.Position = D.Position'Old
                  and then not D.After_Tag
   is
   begin
      D.After_Tag := False;
      while D.Level > 0 loop
         pragma Loop_Invariant (Valid (D));
         pragma Loop_Invariant (D.Position = D.Position'Loop_Entry);
         pragma Loop_Invariant (not D.After_Tag);
         pragma Loop_Variant (Decreases => D.Level);
         D.Remaining (D.Level) := D.Remaining (D.Level) - 1;
         exit when D.Remaining (D.Level) > 0;
         D.Level := D.Level - 1;
      end loop;
   end Finish_Item;

   procedure Next
     (D : in out Decoder; Input : Byte_Array;
      Got : out Item; Stat : out Decode_Status)
   is
      Left : constant Natural := Input'Length - D.Position;
      IB, Major, Info : Byte;
      Arg : Unsigned_64 := 0;
      Head : Natural;          --  bytes of the initial byte and argument
      P : Natural;
   begin
      Got := (Kind => Null_Value, Value => 0, First => 0);
      if Left = 0 then
         Stat := (if Complete (D) then End_Of_Input else Truncated);
         return;
      end if;
      P := Input'First + D.Position;
      IB := Input (P);
      Major := IB / 32;
      Info := IB mod 32;

      --  The argument, RFC 8949 section 3
      if Info < 24 then
         Arg := Unsigned_64 (Info);
         Head := 1;
      elsif Info <= 27 then
         Head := (case Info is when 24 => 2, when 25 => 3,
                              when 26 => 5, when others => 9);
         if Left < Head then
            Stat := Truncated;
            return;
         end if;
         for K in 1 .. Head - 1 loop
            Arg := Arg * 256 + Unsigned_64 (Input (P + K));
         end loop;
      elsif Info <= 30 then
         Stat := Malformed;
         return;
      else
         --  31: indefinite length, or "break"
         Stat := (if Major in 2 .. 5 then Not_Supported else Malformed);
         return;
      end if;

      pragma Assert (Head <= Left);
      case Major is
         when 0 | 1 =>
            Got := (Kind => (if Major = 0 then Unsigned_Int else Negative_Int),
                    Value => Arg, First => 0);
            D.Position := D.Position + Head;
            Finish_Item (D);

         when 2 | 3 =>
            if Arg > Unsigned_64 (Left - Head) then
               Stat := Truncated;
               return;
            end if;
            declare
               N : constant Natural := Natural (Arg);
               First : constant Natural := P + Head;
            begin
               pragma Assert (N <= Left - Head);
               pragma Assert (First - Input'First + N <= Input'Length);
               pragma Assert (Unsigned_64 (N) = Arg);
               pragma Assert (Unsigned_64 (First - Input'First) + Arg
                              = Unsigned_64 (First - Input'First + N));
               if Major = 3
                 and then not Valid_UTF_8 (Input (First .. First + N - 1))
               then
                  Stat := Invalid_Text;
                  return;
               end if;
               Got := (Kind => (if Major = 2 then Byte_String else Text_String),
                       Value => Arg, First => First);
               pragma Assert
                 (Unsigned_64 (Got.First - Input'First) + Got.Value
                  <= Unsigned_64 (Input'Length));
               D.Position := D.Position + Head + N;
            end;
            pragma Assert
              (Got.Kind in String_Kind and then Got.First >= Input'First
               and then Unsigned_64 (Got.First - Input'First) + Got.Value
                        <= Unsigned_64 (Input'Length));
            Finish_Item (D);

         when 4 | 5 =>
            --  Each item takes at least one byte: more than are left
            --  can never come
            if Arg > Unsigned_64 (Left - Head)
              or else (Major = 5 and then 2 * Arg > Unsigned_64 (Left - Head))
            then
               Stat := Truncated;
               return;
            end if;
            Got := (Kind => (if Major = 4 then Array_Head else Map_Head),
                    Value => Arg, First => 0);
            if Arg = 0 then
               D.Position := D.Position + Head;
               Finish_Item (D);
            elsif D.Level = Max_Depth then
               Stat := Too_Deep;
               return;
            else
               D.Position := D.Position + Head;
               D.After_Tag := False;
               D.Level := D.Level + 1;
               D.Remaining (D.Level) := (if Major = 5 then 2 * Arg else Arg);
            end if;

         when 6 =>
            Got := (Kind => Tag_Head, Value => Arg, First => 0);
            D.Position := D.Position + Head;
            D.After_Tag := True;

         when others =>
            --  Major type 7, RFC 8949 section 3.3
            case Info is
               when 20 => Got.Kind := False_Value;
               when 21 => Got.Kind := True_Value;
               when 22 => Got.Kind := Null_Value;
               when 23 => Got.Kind := Undefined_Value;
               when 24 =>
                  --  Two-byte simple values below 32 are not well-formed
                  if Arg < 32 then
                     Stat := Malformed;
                     return;
                  end if;
                  Got := (Kind => Simple_Value, Value => Arg, First => 0);
               when 25 => Got := (Kind => Float_16, Value => Arg, First => 0);
               when 26 => Got := (Kind => Float_32, Value => Arg, First => 0);
               when 27 => Got := (Kind => Float_64, Value => Arg, First => 0);
               when others =>
                  Got := (Kind => Simple_Value, Value => Arg, First => 0);
            end case;
            D.Position := D.Position + Head;
            Finish_Item (D);
      end case;
      Stat := Ok;
   end Next;

   procedure Skip
     (D : in out Decoder; Input : Byte_Array; Stat : out Decode_Status)
   is
      Start_Level : constant Natural := D.Level;
      Got : Item;
   begin
      loop
         pragma Loop_Invariant (Valid (D) and then D.Position <= Input'Length);
         pragma Loop_Variant (Increases => D.Position);
         pragma Warnings
           (GNATprove, Off, """Got"" is set by ""Next"" but not used",
            Reason => "Skip only needs the position");
         Next (D, Input, Got, Stat);
         pragma Warnings
           (GNATprove, On, """Got"" is set by ""Next"" but not used");
         pragma Assert (D.Position <= Input'Length);
         exit when Stat /= Ok;
         exit when D.Level <= Start_Level and then not D.After_Tag;
         if D.Position = Input'Length then
            Stat := Truncated;
            exit;
         end if;
      end loop;
   end Skip;

   ----------------------------------------------------------------

   procedure Start (E : out Encoder) is
   begin
      E := (Position => 0, Overflow => False);
   end Start;

   function Head_Size (Arg : Unsigned_64) return Positive is
     (if Arg < 24 then 1
      elsif Arg <= 16#FF# then 2
      elsif Arg <= 16#FFFF# then 3
      elsif Arg <= 16#FFFF_FFFF# then 5
      else 9)
     with Post => Head_Size'Result <= 9;

   --  Whether Extra more bytes fit; if not, overflow for good
   function Fits (E : Encoder; Output : Byte_Array; Extra : Natural)
     return Boolean is
     (not E.Overflow
      and then E.Position <= Output'Length
      and then Extra <= Output'Length - E.Position);

   procedure Write_Head
     (E : in out Encoder; Output : in out Byte_Array;
      Major : Byte; Arg : Unsigned_64)
     with Pre  => Major <= 7 and then Fits (E, Output, Head_Size (Arg)),
          Post => E.Position = E.Position'Old + Head_Size (Arg)
                  and then E.Overflow = E.Overflow'Old
   is
      N : constant Positive := Head_Size (Arg);
      P : constant Natural := Output'First + E.Position;
      Info : constant Byte :=
        (case N is
            when 1 => Byte (Arg),
            when 2 => 24,
            when 3 => 25,
            when 5 => 26,
            when others => 27);
      V : Unsigned_64 := Arg;
   begin
      Output (P) := Major * 32 + Info;
      for K in reverse 1 .. N - 1 loop
         Output (P + K) := Byte (V and 16#FF#);
         V := Shift_Right (V, 8);
      end loop;
      E.Position := E.Position + N;
   end Write_Head;

   procedure Put_Head
     (E : in out Encoder; Output : in out Byte_Array;
      Major : Byte; Arg : Unsigned_64)
     with Pre  => Major <= 7 and then E.Position <= Output'Length,
          Post => E.Position <= Output'Length
   is
   begin
      if Fits (E, Output, Head_Size (Arg)) then
         Write_Head (E, Output, Major, Arg);
      else
         E.Overflow := True;
      end if;
   end Put_Head;

   procedure Put_Unsigned
     (E : in out Encoder; Output : in out Byte_Array; Value : Unsigned_64) is
   begin
      Put_Head (E, Output, 0, Value);
   end Put_Unsigned;

   procedure Put_Negative
     (E : in out Encoder; Output : in out Byte_Array; N : Unsigned_64) is
   begin
      Put_Head (E, Output, 1, N);
   end Put_Negative;

   procedure Put_Integer
     (E : in out Encoder; Output : in out Byte_Array;
      Value : Long_Long_Integer) is
   begin
      if Value >= 0 then
         Put_Head (E, Output, 0, Unsigned_64 (Value));
      else
         Put_Head (E, Output, 1, Unsigned_64 (-(Value + 1)));
      end if;
   end Put_Integer;

   procedure Put_Bytes
     (E : in out Encoder; Output : in out Byte_Array; Data : Byte_Array)
   is
      Len : constant Unsigned_64 := Unsigned_64 (Data'Length);
   begin
      if Data'Length <= Natural'Last - 9
        and then Fits (E, Output, Head_Size (Len) + Data'Length)
      then
         Write_Head (E, Output, 2, Len);
         Output (Output'First + E.Position
                 .. Output'First + E.Position + Data'Length - 1) := Data;
         E.Position := E.Position + Data'Length;
      else
         E.Overflow := True;
      end if;
   end Put_Bytes;

   procedure Put_Text
     (E : in out Encoder; Output : in out Byte_Array; Text : String)
   is
      Len : constant Unsigned_64 := Unsigned_64 (Text'Length);
   begin
      if Text'Length <= Natural'Last - 9
        and then Fits (E, Output, Head_Size (Len) + Text'Length)
      then
         Write_Head (E, Output, 3, Len);
         for K in 0 .. Text'Length - 1 loop
            Output (Output'First + E.Position + K) :=
              Character'Pos (Text (Text'First + K));
         end loop;
         E.Position := E.Position + Text'Length;
      else
         E.Overflow := True;
      end if;
   end Put_Text;

   procedure Put_Array_Head
     (E : in out Encoder; Output : in out Byte_Array; Count : Unsigned_64) is
   begin
      Put_Head (E, Output, 4, Count);
   end Put_Array_Head;

   procedure Put_Map_Head
     (E : in out Encoder; Output : in out Byte_Array; Pairs : Unsigned_64) is
   begin
      Put_Head (E, Output, 5, Pairs);
   end Put_Map_Head;

   procedure Put_Tag
     (E : in out Encoder; Output : in out Byte_Array; Tag : Unsigned_64) is
   begin
      Put_Head (E, Output, 6, Tag);
   end Put_Tag;

   procedure Put_Boolean
     (E : in out Encoder; Output : in out Byte_Array; Value : Boolean) is
   begin
      Put_Head (E, Output, 7, (if Value then 21 else 20));
   end Put_Boolean;

   procedure Put_Null (E : in out Encoder; Output : in out Byte_Array) is
   begin
      Put_Head (E, Output, 7, 22);
   end Put_Null;

   procedure Put_Undefined (E : in out Encoder; Output : in out Byte_Array) is
   begin
      Put_Head (E, Output, 7, 23);
   end Put_Undefined;

   procedure Put_Simple
     (E : in out Encoder; Output : in out Byte_Array; Value : Byte) is
   begin
      --  0 .. 23 in the initial byte, 32 .. 255 in one more byte
      Put_Head (E, Output, 7, Unsigned_64 (Value));
   end Put_Simple;

   procedure Put_Float
     (E : in out Encoder; Output : in out Byte_Array;
      Kind : Float_Kind; Bits : Unsigned_64)
   is
      N : constant Positive :=
        (case Kind is when Float_16 => 3, when Float_32 => 5,
                      when Float_64 => 9);
      P : Natural;
      V : Unsigned_64 := Bits;
   begin
      if not Fits (E, Output, N) then
         E.Overflow := True;
         return;
      end if;
      P := Output'First + E.Position;
      Output (P) := 16#E0# + (case Kind is when Float_16 => 25,
                                          when Float_32 => 26,
                                          when Float_64 => 27);
      for K in reverse 1 .. N - 1 loop
         Output (P + K) := Byte (V and 16#FF#);
         V := Shift_Right (V, 8);
      end loop;
      E.Position := E.Position + N;
   end Put_Float;
end Keel.CBOR;
