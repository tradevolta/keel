--  SPDX-License-Identifier: Apache-2.0
package body Keel.BLE.ATT
  with SPARK_Mode
is
   procedure Put_U16
     (Buf : in out Byte_Array; At_Pos : Buffer_Index; V : Unsigned_16)
     with Pre => At_Pos >= Buf'First
                 and then At_Pos < Buf'Last
                 and then At_Pos <= Buffer_Index'Last - 1
   is
   begin
      Buf (At_Pos)     := Byte (V and 16#FF#);
      Buf (At_Pos + 1) := Byte (Shift_Right (V, 8) and 16#FF#);
   end Put_U16;

   function Get_U16
     (Buf : Byte_Array; At_Pos : Buffer_Index) return Unsigned_16
   is
     (Unsigned_16 (Buf (At_Pos))
      or Shift_Left (Unsigned_16 (Buf (At_Pos + 1)), 8))
     with Pre => At_Pos >= Buf'First
                 and then At_Pos < Buf'Last
                 and then At_Pos <= Buffer_Index'Last - 1;

   procedure Parse_Opcode
     (PDU : Byte_Array; Opcode : out Byte; Stat : out Codec_Status)
   is
   begin
      Opcode := 0;
      if PDU'Length < 1 then
         Stat := Incomplete;
         return;
      end if;
      Opcode := PDU (PDU'First);
      Stat := Ok;
   end Parse_Opcode;

   procedure Build_Error
     (Output     : in out Byte_Array;
      Req_Opcode : Byte;
      Handle     : Unsigned_16;
      Error      : Byte;
      Length     : out Natural;
      Stat       : out Codec_Status)
   is
   begin
      Length := 0;
      if Output'Length < 5 then
         Stat := No_Room;
         return;
      end if;
      Output (Output'First) := Op_Error_Rsp;
      Output (Output'First + 1) := Req_Opcode;
      Put_U16 (Output, Output'First + 2, Handle);
      Output (Output'First + 4) := Error;
      Length := 5;
      Stat := Ok;
   end Build_Error;

   procedure Parse_Exchange_MTU_Req
     (PDU : Byte_Array; Client_MTU : out Unsigned_16; Stat : out Codec_Status)
   is
   begin
      Client_MTU := 0;
      if PDU'Length < 3 then
         Stat := Incomplete;
         return;
      end if;
      if PDU (PDU'First) /= Op_Exchange_MTU_Req then
         Stat := Malformed;
         return;
      end if;
      Client_MTU := Get_U16 (PDU, PDU'First + 1);
      if Client_MTU < Default_MTU then
         Stat := Malformed;
         Client_MTU := 0;
         return;
      end if;
      Stat := Ok;
   end Parse_Exchange_MTU_Req;

   procedure Build_Exchange_MTU_Rsp
     (Output     : in out Byte_Array;
      Server_MTU : Unsigned_16;
      Length     : out Natural;
      Stat       : out Codec_Status)
   is
   begin
      Length := 0;
      if Output'Length < 3 then
         Stat := No_Room;
         return;
      end if;
      Output (Output'First) := Op_Exchange_MTU_Rsp;
      Put_U16 (Output, Output'First + 1, Server_MTU);
      Length := 3;
      Stat := Ok;
   end Build_Exchange_MTU_Rsp;

   procedure Parse_Find_Info_Req
     (PDU   : Byte_Array;
      Start : out Unsigned_16;
      Last  : out Unsigned_16;
      Stat  : out Codec_Status)
   is
   begin
      Start := 0;
      Last := 0;
      if PDU'Length < 5 then
         Stat := Incomplete;
         return;
      end if;
      if PDU (PDU'First) /= Op_Find_Info_Req then
         Stat := Malformed;
         return;
      end if;
      Start := Get_U16 (PDU, PDU'First + 1);
      Last := Get_U16 (PDU, PDU'First + 3);
      if Start = 0 or else Start > Last then
         Stat := Malformed;
         Start := 0;
         Last := 0;
         return;
      end if;
      Stat := Ok;
   end Parse_Find_Info_Req;

   procedure Build_Find_Info_Rsp_16
     (Output : in out Byte_Array;
      Pairs  : Byte_Array;
      Length : out Natural;
      Stat   : out Codec_Status)
   is
      Need : constant Natural := 2 + Pairs'Length;
   begin
      Length := 0;
      if Output'Length < Need then
         Stat := No_Room;
         return;
      end if;
      Output (Output'First) := Op_Find_Info_Rsp;
      Output (Output'First + 1) := 16#01#;  --  16-bit UUIDs
      for I in Pairs'Range loop
         pragma Loop_Invariant
           (Output'First + 2 + (I - Pairs'First) <= Output'Last);
         Output (Output'First + 2 + (I - Pairs'First)) := Pairs (I);
      end loop;
      Length := Need;
      Stat := Ok;
   end Build_Find_Info_Rsp_16;

   procedure Parse_Handle_Range_UUID
     (PDU        : Byte_Array;
      Want_Op    : Byte;
      Start      : out Unsigned_16;
      Last       : out Unsigned_16;
      UUID_First : out Natural;
      UUID_Last  : out Natural;
      UUID_Len   : out Natural;
      Stat       : out Codec_Status)
   is
      Rest : Natural;
   begin
      Start := 0;
      Last := 0;
      UUID_First := 0;
      UUID_Last := 0;
      UUID_Len := 0;
      if PDU'Length < 7 then
         Stat := Incomplete;
         return;
      end if;
      if PDU (PDU'First) /= Want_Op then
         Stat := Malformed;
         return;
      end if;
      Start := Get_U16 (PDU, PDU'First + 1);
      Last := Get_U16 (PDU, PDU'First + 3);
      Rest := PDU'Length - 5;
      if Rest /= 2 and then Rest /= 16 then
         Stat := Malformed;
         Start := 0;
         Last := 0;
         return;
      end if;
      if Start = 0 or else Start > Last then
         Stat := Malformed;
         Start := 0;
         Last := 0;
         return;
      end if;
      UUID_Len := Rest;
      UUID_First := PDU'First + 5;
      UUID_Last := PDU'Last;
      Stat := Ok;
   end Parse_Handle_Range_UUID;

   procedure Parse_Read_By_Type_Req
     (PDU        : Byte_Array;
      Start      : out Unsigned_16;
      Last       : out Unsigned_16;
      UUID_First : out Natural;
      UUID_Last  : out Natural;
      UUID_Len   : out Natural;
      Stat       : out Codec_Status)
   is
   begin
      Parse_Handle_Range_UUID
        (PDU, Op_Read_By_Type_Req, Start, Last,
         UUID_First, UUID_Last, UUID_Len, Stat);
   end Parse_Read_By_Type_Req;

   procedure Parse_Read_Req
     (PDU : Byte_Array; Handle : out Unsigned_16; Stat : out Codec_Status)
   is
   begin
      Handle := 0;
      if PDU'Length < 3 then
         Stat := Incomplete;
         return;
      end if;
      if PDU (PDU'First) /= Op_Read_Req then
         Stat := Malformed;
         return;
      end if;
      Handle := Get_U16 (PDU, PDU'First + 1);
      if Handle = 0 then
         Stat := Malformed;
         return;
      end if;
      Stat := Ok;
   end Parse_Read_Req;

   procedure Build_Read_Rsp
     (Output : in out Byte_Array;
      Value  : Byte_Array;
      Length : out Natural;
      Stat   : out Codec_Status)
   is
      Need : constant Natural := 1 + Value'Length;
   begin
      Length := 0;
      if Output'Length < Need then
         Stat := No_Room;
         return;
      end if;
      Output (Output'First) := Op_Read_Rsp;
      if Value'Length > 0 then
         for I in Value'Range loop
            pragma Loop_Invariant
              (Output'First + 1 + (I - Value'First) <= Output'Last);
            Output (Output'First + 1 + (I - Value'First)) := Value (I);
         end loop;
      end if;
      Length := Need;
      Stat := Ok;
   end Build_Read_Rsp;

   procedure Parse_Read_By_Group_Req
     (PDU        : Byte_Array;
      Start      : out Unsigned_16;
      Last       : out Unsigned_16;
      UUID_First : out Natural;
      UUID_Last  : out Natural;
      UUID_Len   : out Natural;
      Stat       : out Codec_Status)
   is
   begin
      Parse_Handle_Range_UUID
        (PDU, Op_Read_By_Group_Type_Req, Start, Last,
         UUID_First, UUID_Last, UUID_Len, Stat);
   end Parse_Read_By_Group_Req;

   procedure Build_Read_By_Group_Rsp
     (Output     : in out Byte_Array;
      Attr       : Unsigned_16;
      End_Group  : Unsigned_16;
      Value      : Byte_Array;
      Length     : out Natural;
      Stat       : out Codec_Status)
   is
      Item : constant Natural := 4 + Value'Length;
      Need : constant Natural := 2 + Item;
   begin
      Length := 0;
      if Attr = 0 or else End_Group < Attr then
         Stat := Invalid;
         return;
      end if;
      if Output'Length < Need then
         Stat := No_Room;
         return;
      end if;
      Output (Output'First) := Op_Read_By_Group_Type_Rsp;
      Output (Output'First + 1) := Byte (Item);
      Put_U16 (Output, Output'First + 2, Attr);
      Put_U16 (Output, Output'First + 4, End_Group);
      for I in Value'Range loop
         pragma Loop_Invariant
           (Output'First + 6 + (I - Value'First) <= Output'Last);
         Output (Output'First + 6 + (I - Value'First)) := Value (I);
      end loop;
      Length := Need;
      Stat := Ok;
   end Build_Read_By_Group_Rsp;

   procedure Build_Read_By_Type_Rsp
     (Output : in out Byte_Array;
      Handle : Unsigned_16;
      Value  : Byte_Array;
      Length : out Natural;
      Stat   : out Codec_Status)
   is
      Item : constant Natural := 2 + Value'Length;
      Need : constant Natural := 2 + Item;
   begin
      Length := 0;
      if Handle = 0 then
         Stat := Invalid;
         return;
      end if;
      if Output'Length < Need then
         Stat := No_Room;
         return;
      end if;
      Output (Output'First) := Op_Read_By_Type_Rsp;
      Output (Output'First + 1) := Byte (Item);
      Put_U16 (Output, Output'First + 2, Handle);
      for I in Value'Range loop
         pragma Loop_Invariant
           (Output'First + 4 + (I - Value'First) <= Output'Last);
         Output (Output'First + 4 + (I - Value'First)) := Value (I);
      end loop;
      Length := Need;
      Stat := Ok;
   end Build_Read_By_Type_Rsp;

   procedure Parse_Write_Req
     (PDU         : Byte_Array;
      Handle      : out Unsigned_16;
      Value_First : out Natural;
      Value_Last  : out Natural;
      Value_Len   : out Natural;
      Is_Command  : out Boolean;
      Stat        : out Codec_Status)
   is
      Op : Byte;
   begin
      Handle := 0;
      Value_First := 0;
      Value_Last := 0;
      Value_Len := 0;
      Is_Command := False;
      if PDU'Length < 3 then
         Stat := Incomplete;
         return;
      end if;
      Op := PDU (PDU'First);
      if Op /= Op_Write_Req and then Op /= Op_Write_Cmd then
         Stat := Malformed;
         return;
      end if;
      Handle := Get_U16 (PDU, PDU'First + 1);
      if Handle = 0 then
         Stat := Malformed;
         return;
      end if;
      Is_Command := Op = Op_Write_Cmd;
      Value_Len := PDU'Length - 3;
      if Value_Len > 0 then
         Value_First := PDU'First + 3;
         Value_Last := PDU'Last;
      end if;
      Stat := Ok;
   end Parse_Write_Req;

   procedure Build_Write_Rsp
     (Output : in out Byte_Array;
      Length : out Natural;
      Stat   : out Codec_Status)
   is
   begin
      Length := 0;
      if Output'Length < 1 then
         Stat := No_Room;
         return;
      end if;
      Output (Output'First) := Op_Write_Rsp;
      Length := 1;
      Stat := Ok;
   end Build_Write_Rsp;
end Keel.BLE.ATT;
