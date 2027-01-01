--  SPDX-License-Identifier: Apache-2.0
--  Keel.BLE.HCI (experimental): HCI command, event and ACL packet
--  codecs, SPARK and proved free of run-time errors. Layouts are
--  those of Bluetooth Core Specification Vol 4, Part E. Packets on
--  the Keel transport are H4: one type octet, then the HCI payload.
--  The CYW43439 gSPI path prefixes a 4-octet header; that framing
--  is the transport's job, not this codec's.
with Interfaces; use Interfaces;

package Keel.BLE.HCI
  with SPARK_Mode
is
   subtype Byte is Keel.BLE.Byte;
   subtype Byte_Array is Keel.BLE.Byte_Array;
   subtype BD_Addr is Keel.BLE.BD_Addr;

   --  H4 packet types (Vol 4, Part A, section 2)
   H4_Command : constant Byte := 16#01#;
   H4_ACL     : constant Byte := 16#02#;
   H4_SCO     : constant Byte := 16#03#;
   H4_Event   : constant Byte := 16#04#;

   Max_Param : constant := 255;
   --  H4 type + opcode + plen + 255 params
   Max_Command_Packet : constant := 1 + 3 + Max_Param;
   --  H4 type + event + plen + 255 params
   Max_Event_Packet   : constant := 1 + 2 + Max_Param;
   --  H4 type + handle/flags + length + LE ACL (default 27, allow 251)
   Max_ACL_Payload    : constant := 251;
   Max_ACL_Packet     : constant := 1 + 4 + Max_ACL_Payload;

   --  Opcodes used by the spike peripheral (Vol 4, Part E, 7.x)
   Op_Reset                    : constant Unsigned_16 := 16#0C03#;
   Op_Set_Event_Mask           : constant Unsigned_16 := 16#0C01#;
   Op_LE_Set_Event_Mask        : constant Unsigned_16 := 16#2001#;
   Op_Read_BD_ADDR             : constant Unsigned_16 := 16#1009#;
   Op_LE_Set_Adv_Parameters    : constant Unsigned_16 := 16#2006#;
   Op_LE_Set_Adv_Data          : constant Unsigned_16 := 16#2008#;
   Op_LE_Set_Scan_Rsp_Data     : constant Unsigned_16 := 16#2009#;
   Op_LE_Set_Advertise_Enable  : constant Unsigned_16 := 16#200A#;
   Op_Disconnect               : constant Unsigned_16 := 16#0406#;

   --  Event codes
   Ev_Disconnection_Complete   : constant Byte := 16#05#;
   Ev_Command_Complete         : constant Byte := 16#0E#;
   Ev_Command_Status           : constant Byte := 16#0F#;
   Ev_Number_Of_Completed      : constant Byte := 16#13#;
   Ev_LE_Meta                  : constant Byte := 16#3E#;

   LE_Connection_Complete      : constant Byte := 16#01#;

   type Codec_Status is
     (Ok,
      Incomplete,
      Malformed,
      Unsupported,
      Invalid,
      No_Room);

   function Opcode (OGF : Byte; OCF : Unsigned_16) return Unsigned_16 is
     (Shift_Left (Unsigned_16 (OGF and 16#3F#), 10) or (OCF and 16#03FF#))
     with Pre => OGF <= 16#3F# and then OCF <= 16#03FF#;

   function OGF_Of (Op : Unsigned_16) return Byte is
     (Byte (Shift_Right (Op, 10) and 16#3F#));

   function OCF_Of (Op : Unsigned_16) return Unsigned_16 is
     (Op and 16#03FF#);

   --  Build an H4 command: 01 | opcode LE | plen | params
   procedure Build_Command
     (Output : in out Byte_Array;
      Op     : Unsigned_16;
      Params : Byte_Array;
      Length : out Natural;
      Stat   : out Codec_Status)
     with Pre  => Params'Length <= Max_Param,
          Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   --  Parse an H4 command. Params_First/Last bound the parameter
   --  octets inside Input. Empty params: Last = First - 1 is not
   --  used; Params_Len is 0 and First/Last are 0.
   procedure Parse_Command
     (Input        : Byte_Array;
      Op           : out Unsigned_16;
      Params_First : out Natural;
      Params_Last  : out Natural;
      Params_Len   : out Natural;
      Stat         : out Codec_Status)
     with Post => (if Stat = Ok
                   then Params_Len <= Max_Param
                        and then Params_Len + 4 = Input'Length
                        and then (if Params_Len = 0
                                  then Params_First = 0
                                       and then Params_Last = 0
                                  else Params_First >= Input'First
                                       and then Params_Last <= Input'Last
                                       and then Params_Last >= Params_First
                                       and then Params_Last - Params_First + 1
                                            = Params_Len)
                   else Params_Len = 0);

   --  Parse an H4 event.
   procedure Parse_Event
     (Input        : Byte_Array;
      Code         : out Byte;
      Params_First : out Natural;
      Params_Last  : out Natural;
      Params_Len   : out Natural;
      Stat         : out Codec_Status)
     with Post => (if Stat = Ok
                   then Params_Len <= Max_Param
                        and then Params_Len + 3 = Input'Length
                        and then (if Params_Len = 0
                                  then Params_First = 0
                                       and then Params_Last = 0
                                  else Params_First >= Input'First
                                       and then Params_Last <= Input'Last
                                       and then Params_Last >= Params_First
                                       and then Params_Last - Params_First + 1
                                            = Params_Len)
                   else Params_Len = 0);

   --  Command Complete: Num_Packets, opcode, status (first return
   --  octet when present). Return_First/Last bound remaining return
   --  parameters after the status octet, or 0 when none.
   procedure Parse_Command_Complete
     (Input         : Byte_Array;
      Op            : out Unsigned_16;
      Status        : out Byte;
      Return_First  : out Natural;
      Return_Last   : out Natural;
      Return_Len    : out Natural;
      Stat          : out Codec_Status)
     with Post => (if Stat /= Ok then Return_Len = 0);

   --  LE Connection Complete (subevent of LE Meta). Peer address is
   --  little-endian as on HCI.
   procedure Parse_LE_Connection_Complete
     (Input   : Byte_Array;
      Status  : out Byte;
      Handle  : out Unsigned_16;
      Role    : out Byte;
      Peer    : out BD_Addr;
      Stat    : out Codec_Status);

   --  H4 ACL: type, handle (12 bits) + PB/BC flags, length, payload
   procedure Build_ACL
     (Output  : in out Byte_Array;
      Handle  : Unsigned_16;
      PB_Flag : Byte;
      Payload : Byte_Array;
      Length  : out Natural;
      Stat    : out Codec_Status)
     with Pre  => Handle <= 16#0FFF#
                  and then PB_Flag <= 3
                  and then Payload'Length <= Max_ACL_Payload,
          Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   procedure Parse_ACL
     (Input         : Byte_Array;
      Handle        : out Unsigned_16;
      PB_Flag       : out Byte;
      BC_Flag       : out Byte;
      Payload_First : out Natural;
      Payload_Last  : out Natural;
      Payload_Len   : out Natural;
      Stat          : out Codec_Status)
     with Post => (if Stat = Ok
                   then Payload_Len <= Max_ACL_Payload
                        and then Payload_Len + 5 = Input'Length
                        and then (if Payload_Len = 0
                                  then Payload_First = 0
                                       and then Payload_Last = 0
                                  else Payload_First >= Input'First
                                       and then Payload_Last <= Input'Last
                                       and then Payload_Last >= Payload_First
                                       and then
                                         Payload_Last - Payload_First + 1
                                           = Payload_Len)
                   else Payload_Len = 0);

   --  Advertising parameters for a connectable undirected advertiser
   --  (ADV_IND), public address, all three channels. Interval is in
   --  0.625 ms units, 0x0020 .. 0x4000.
   procedure Adv_Params_Connectable
     (Interval_Min : Unsigned_16;
      Interval_Max : Unsigned_16;
      Params       : out Byte_Array;
      Stat         : out Codec_Status)
     with Pre => Params'Length = 15;
end Keel.BLE.HCI;
