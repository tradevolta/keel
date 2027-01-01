--  SPDX-License-Identifier: Apache-2.0
--  Keel.BLE.ATT (experimental): Attribute Protocol PDUs used by a
--  minimal GATT server, SPARK and proved free of run-time errors.
--  Bluetooth Core Specification Vol 3, Part F. Default ATT_MTU is 23.
with Interfaces; use Interfaces;

package Keel.BLE.ATT
  with SPARK_Mode
is
   subtype Byte is Keel.BLE.Byte;
   subtype Byte_Array is Keel.BLE.Byte_Array;

   Default_MTU : constant := 23;
   Max_MTU     : constant := 247;

   --  Opcodes (Vol 3, Part F, 3.4.8)
   Op_Error_Rsp              : constant Byte := 16#01#;
   Op_Exchange_MTU_Req       : constant Byte := 16#02#;
   Op_Exchange_MTU_Rsp       : constant Byte := 16#03#;
   Op_Find_Info_Req          : constant Byte := 16#04#;
   Op_Find_Info_Rsp          : constant Byte := 16#05#;
   Op_Read_By_Type_Req       : constant Byte := 16#08#;
   Op_Read_By_Type_Rsp       : constant Byte := 16#09#;
   Op_Read_Req               : constant Byte := 16#0A#;
   Op_Read_Rsp               : constant Byte := 16#0B#;
   Op_Read_By_Group_Type_Req : constant Byte := 16#10#;
   Op_Read_By_Group_Type_Rsp : constant Byte := 16#11#;
   Op_Write_Req              : constant Byte := 16#12#;
   Op_Write_Rsp              : constant Byte := 16#13#;
   Op_Handle_Value_Ntf       : constant Byte := 16#1B#;
   Op_Write_Cmd              : constant Byte := 16#52#;

   --  Error codes (Vol 3, Part F, 3.4.1.1)
   Err_Invalid_Handle        : constant Byte := 16#01#;
   Err_Read_Not_Permitted    : constant Byte := 16#02#;
   Err_Write_Not_Permitted   : constant Byte := 16#03#;
   Err_Invalid_PDU           : constant Byte := 16#04#;
   Err_Req_Not_Supported     : constant Byte := 16#06#;
   Err_Invalid_Offset        : constant Byte := 16#07#;
   Err_Attr_Not_Found        : constant Byte := 16#0A#;
   Err_Invalid_Attr_Len      : constant Byte := 16#0D#;

   UUID_Primary_Service : constant Unsigned_16 := 16#2800#;
   UUID_Characteristic  : constant Unsigned_16 := 16#2803#;
   UUID_CCCD            : constant Unsigned_16 := 16#2902#;

   type Codec_Status is
     (Ok, Incomplete, Malformed, Unsupported, Invalid, No_Room);

   procedure Parse_Opcode
     (PDU : Byte_Array; Opcode : out Byte; Stat : out Codec_Status)
     with Post => (if Stat /= Ok then Opcode = 0);

   procedure Build_Error
     (Output     : in out Byte_Array;
      Req_Opcode : Byte;
      Handle     : Unsigned_16;
      Error      : Byte;
      Length     : out Natural;
      Stat       : out Codec_Status)
     with Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   procedure Parse_Exchange_MTU_Req
     (PDU : Byte_Array; Client_MTU : out Unsigned_16; Stat : out Codec_Status)
     with Post => (if Stat /= Ok then Client_MTU = 0);

   procedure Build_Exchange_MTU_Rsp
     (Output     : in out Byte_Array;
      Server_MTU : Unsigned_16;
      Length     : out Natural;
      Stat       : out Codec_Status)
     with Pre  => Server_MTU >= Default_MTU,
          Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   procedure Parse_Find_Info_Req
     (PDU   : Byte_Array;
      Start : out Unsigned_16;
      Last  : out Unsigned_16;
      Stat  : out Codec_Status)
     with Post => (if Stat /= Ok then Start = 0 and then Last = 0);

   --  Format 1: 16-bit UUIDs. Pairs is Handle, UUID, Handle, UUID, ...
   procedure Build_Find_Info_Rsp_16
     (Output : in out Byte_Array;
      Pairs  : Byte_Array;
      Length : out Natural;
      Stat   : out Codec_Status)
     with Pre  => Pairs'Length mod 4 = 0 and then Pairs'Length > 0,
          Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   procedure Parse_Read_By_Type_Req
     (PDU       : Byte_Array;
      Start     : out Unsigned_16;
      Last      : out Unsigned_16;
      UUID_First : out Natural;
      UUID_Last  : out Natural;
      UUID_Len   : out Natural;
      Stat      : out Codec_Status)
     with Post => (if Stat = Ok
                   then UUID_Len in 2 | 16
                        and then UUID_First >= PDU'First
                        and then UUID_Last <= PDU'Last
                        and then UUID_Last - UUID_First + 1 = UUID_Len
                   else UUID_Len = 0);

   procedure Parse_Read_Req
     (PDU : Byte_Array; Handle : out Unsigned_16; Stat : out Codec_Status)
     with Post => (if Stat /= Ok then Handle = 0);

   procedure Build_Read_Rsp
     (Output : in out Byte_Array;
      Value  : Byte_Array;
      Length : out Natural;
      Stat   : out Codec_Status)
     with Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   procedure Parse_Read_By_Group_Req
     (PDU        : Byte_Array;
      Start      : out Unsigned_16;
      Last       : out Unsigned_16;
      UUID_First : out Natural;
      UUID_Last  : out Natural;
      UUID_Len   : out Natural;
      Stat       : out Codec_Status)
     with Post => (if Stat = Ok
                   then UUID_Len in 2 | 16
                        and then UUID_First >= PDU'First
                        and then UUID_Last <= PDU'Last
                        and then UUID_Last - UUID_First + 1 = UUID_Len
                   else UUID_Len = 0);

   --  One group: attr handle, end group handle, value
   procedure Build_Read_By_Group_Rsp
     (Output     : in out Byte_Array;
      Attr       : Unsigned_16;
      End_Group  : Unsigned_16;
      Value      : Byte_Array;
      Length     : out Natural;
      Stat       : out Codec_Status)
     with Pre  => Value'Length > 0 and then Value'Length <= 251,
          Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   --  Read By Type response with one item: handle + value
   procedure Build_Read_By_Type_Rsp
     (Output : in out Byte_Array;
      Handle : Unsigned_16;
      Value  : Byte_Array;
      Length : out Natural;
      Stat   : out Codec_Status)
     with Pre  => Value'Length > 0 and then Value'Length <= 250,
          Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   procedure Parse_Write_Req
     (PDU         : Byte_Array;
      Handle      : out Unsigned_16;
      Value_First : out Natural;
      Value_Last  : out Natural;
      Value_Len   : out Natural;
      Is_Command  : out Boolean;
      Stat        : out Codec_Status)
     with Post => (if Stat /= Ok then Value_Len = 0);

   procedure Build_Write_Rsp
     (Output : in out Byte_Array;
      Length : out Natural;
      Stat   : out Codec_Status)
     with Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);
end Keel.BLE.ATT;
