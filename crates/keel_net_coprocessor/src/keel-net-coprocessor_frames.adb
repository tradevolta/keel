--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.Coprocessor_Frames
  with SPARK_Mode
is
   function Type_Of (Code : Byte) return Frame_Type is
   begin
      case Code is
         when 1 => return Request;
         when 2 => return Response;
         when 3 => return Event;
         when 4 => return Ack;
         when others => return Nak;
      end case;
   end Type_Of;

   procedure Put_U16 (Buf : in out Byte_Array; At_Pos : Natural;
                      V : Unsigned_16)
     with Pre => Buf'First = 0 and then At_Pos < Buf'Last
   is
   begin
      Buf (At_Pos)     := Byte (V and 16#FF#);
      Buf (At_Pos + 1) := Byte (Shift_Right (V, 8));
   end Put_U16;

   function U16_At (Buf : Byte_Array; At_Pos : Natural) return Unsigned_16 is
     ((Unsigned_16 (Buf (At_Pos))
       or Shift_Left (Unsigned_16 (Buf (At_Pos + 1)), 8)))
     with Pre => Buf'First = 0 and then At_Pos < Buf'Last;

   function CRC_Of (Data : Byte_Array) return Unsigned_16 is
      CRC : Unsigned_16 := 16#FFFF#;
   begin
      for I in Data'Range loop
         pragma Loop_Invariant (True);
         CRC := CRC_Step (CRC, Data (I));
      end loop;
      return CRC;
   end CRC_Of;

   procedure Encode
     (F : Frame; Output : out Byte_Array; Length : out Natural;
      Stat : out Keel.Net.Net_Status)
   is
      Size : constant Frame_Length := Frame_Size (F.Length);
      CRC  : Unsigned_16;
   begin
      Output := [others => 0];
      Length := 0;
      if Output'Length < Size then
         Stat := Keel.Net.No_Resources;
         return;
      end if;
      Output (0) := SOF;
      Output (1) := Protocol_Version;
      Output (2) := Type_Code (F.Kind);
      Output (3) := 0;
      Put_U16 (Output, 4, F.Seq);
      Put_U16 (Output, 6, F.Command);
      Put_U16 (Output, 8, Unsigned_16 (F.Length));
      for I in 0 .. F.Length - 1 loop
         pragma Loop_Invariant (I <= F.Length);
         Output (Header_Size + I) := F.Payload (I);
      end loop;
      CRC := CRC_Of (Output (1 .. Header_Size + F.Length - 1));
      Put_U16 (Output, Header_Size + F.Length, CRC);
      Length := Size;
      Stat := Keel.Net.Ok;
   end Encode;

   procedure Decode
     (Input : Byte_Array; F : out Frame; Consumed : out Natural;
      Stat : out Decode_Status)
   is
      Start : Natural := 0;
      Found : Boolean := False;
      Len   : Natural;
      Size  : Natural;
      CRC   : Unsigned_16;
      Got   : Unsigned_16;
   begin
      F := (Kind => Request, Seq => 0, Command => 0, Length => 0,
            Payload => [others => 0]);
      Consumed := 0;
      if Input'Length = 0 then
         Stat := Bad_SOF;
         return;
      end if;

      for I in Input'Range loop
         pragma Loop_Invariant (not Found);
         if Input (I) = SOF then
            Start := I;
            Found := True;
            exit;
         end if;
      end loop;

      if not Found then
         Consumed := Input'Length;
         Stat := Bad_SOF;
         return;
      end if;

      --  Skip leading garbage so the next call starts at SOF
      if Start > 0 then
         Consumed := Start;
         Stat := Bad_SOF;
         return;
      end if;

      if Input'Length < Header_Size then
         Stat := Need_More;
         return;
      end if;

      if Input (1) /= Protocol_Version then
         Consumed := 1;
         Stat := Bad_Version;
         return;
      end if;
      if not Valid_Type (Input (2)) then
         Consumed := 1;
         Stat := Bad_Type;
         return;
      end if;
      if Input (3) /= 0 then
         Consumed := 1;
         Stat := Bad_Flags;
         return;
      end if;

      Len := Natural (U16_At (Input, 8));
      if Len > Max_Payload then
         Consumed := 1;
         Stat := Bad_Length;
         return;
      end if;
      Size := Overhead + Len;
      if Input'Length < Size then
         Stat := Need_More;
         return;
      end if;

      CRC := CRC_Of (Input (1 .. Header_Size + Len - 1));
      Got := U16_At (Input, Header_Size + Len);
      if CRC /= Got then
         Consumed := 1;
         Stat := Bad_CRC;
         return;
      end if;

      F.Kind    := Type_Of (Input (2));
      F.Seq     := U16_At (Input, 4);
      F.Command := U16_At (Input, 6);
      F.Length  := Len;
      for I in 0 .. Len - 1 loop
         pragma Loop_Invariant (F.Length = Len);
         F.Payload (I) := Input (Header_Size + I);
      end loop;
      Consumed := Size;
      Stat := Ok;
   end Decode;

   procedure COBS_Encode
     (Input : Byte_Array; Output : out Byte_Array; Length : out Natural;
      Stat : out Keel.Net.Net_Status)
   is
      --  Worst case: a code byte every 254 data bytes, plus start
      --  code and trailing delimiter
      Need : constant Natural :=
        (if Input'Length = 0 then 2
         else COBS_Max_Encoded (Input'Length));
      Out_I : Natural := 1;
      Code_I : Natural := 0;
      Code : Byte := 1;
   begin
      Output := [others => 0];
      Length := 0;
      if Output'Length < Need then
         Stat := Keel.Net.No_Resources;
         return;
      end if;
      if Input'Length = 0 then
         Output (0) := 1;
         Output (1) := 0;
         Length := 2;
         Stat := Keel.Net.Ok;
         return;
      end if;

      if Output'Length < 2 then
         Stat := Keel.Net.No_Resources;
         return;
      end if;
      for I in Input'Range loop
         pragma Loop_Invariant (Out_I in 1 .. Output'Length);
         pragma Loop_Invariant (Code_I < Out_I);
         pragma Loop_Invariant (Code in 1 .. 254);
         pragma Loop_Invariant (Output'Length >= 2);
         if Input (I) = 0 then
            Output (Code_I) := Code;
            Code_I := Out_I;
            if Out_I > Output'Last then
               Stat := Keel.Net.No_Resources;
               return;
            end if;
            Out_I := Out_I + 1;
            Code := 1;
         else
            if Out_I > Output'Last then
               Stat := Keel.Net.No_Resources;
               return;
            end if;
            Output (Out_I) := Input (I);
            Out_I := Out_I + 1;
            if Code = 254 then
               Code := 16#FF#;
            else
               Code := Code + 1;
            end if;
            if Code = 16#FF# then
               Output (Code_I) := Code;
               Code_I := Out_I;
               if Out_I > Output'Last then
                  Stat := Keel.Net.No_Resources;
                  return;
               end if;
               Out_I := Out_I + 1;
               Code := 1;
            end if;
         end if;
      end loop;
      Output (Code_I) := Code;
      if Out_I > Output'Last then
         Stat := Keel.Net.No_Resources;
         return;
      end if;
      Output (Out_I) := 0;
      Length := Out_I + 1;
      Stat := Keel.Net.Ok;
   end COBS_Encode;

   procedure COBS_Decode
     (Input : Byte_Array; Output : out Byte_Array; Length : out Natural;
      Stat : out Keel.Net.Net_Status)
   is
      In_I  : Natural := 0;
      Out_I : Natural := 0;
      Code  : Byte;
      Left  : Natural;
   begin
      Output := [others => 0];
      Length := 0;
      if Input'Length < 2 or else Input (Input'Last) /= 0 then
         Stat := Keel.Net.Protocol_Error;
         return;
      end if;

      for Guard in 1 .. Input'Length loop
         pragma Loop_Invariant (In_I <= Input'Last);
         pragma Loop_Invariant (Out_I <= Output'Length);
         pragma Loop_Invariant (Input'Length <= 1_024);
         exit when In_I >= Input'Last;
         Code := Input (In_I);
         if Code = 0 then
            Stat := Keel.Net.Protocol_Error;
            return;
         end if;
         Left := Natural (Code) - 1;
         In_I := In_I + 1;
         if In_I + Left > Input'Last then
            Stat := Keel.Net.Protocol_Error;
            return;
         end if;
         for K in 1 .. Left loop
            pragma Loop_Invariant (Out_I <= Output'Length);
            pragma Loop_Invariant (In_I <= Input'Last);
            if Out_I > Output'Last then
               Stat := Keel.Net.No_Resources;
               Length := 0;
               return;
            end if;
            if Input (In_I) = 0 then
               Stat := Keel.Net.Protocol_Error;
               Length := 0;
               return;
            end if;
            Output (Out_I) := Input (In_I);
            Out_I := Out_I + 1;
            In_I := In_I + 1;
         end loop;
         if Code /= 16#FF# and then In_I < Input'Last then
            if Out_I > Output'Last then
               Stat := Keel.Net.No_Resources;
               Length := 0;
               return;
            end if;
            Output (Out_I) := 0;
            Out_I := Out_I + 1;
         end if;
      end loop;
      if In_I < Input'Last then
         Stat := Keel.Net.Protocol_Error;
         Length := 0;
         return;
      end if;
      Length := Out_I;
      Stat := Keel.Net.Ok;
   end COBS_Decode;
end Keel.Net.Coprocessor_Frames;
