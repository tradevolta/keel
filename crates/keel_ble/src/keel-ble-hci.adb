--  SPDX-License-Identifier: Apache-2.0
package body Keel.BLE.HCI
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

   procedure Build_Command
     (Output : in out Byte_Array;
      Op     : Unsigned_16;
      Params : Byte_Array;
      Length : out Natural;
      Stat   : out Codec_Status)
   is
      Need : constant Natural := 4 + Params'Length;
   begin
      Length := 0;
      if Output'Length < Need then
         Stat := No_Room;
         return;
      end if;
      Output (Output'First) := H4_Command;
      Put_U16 (Output, Output'First + 1, Op);
      Output (Output'First + 3) := Byte (Params'Length);
      if Params'Length > 0 then
         for I in Params'Range loop
            pragma Loop_Invariant
              (Output'First + 4 + (I - Params'First) <= Output'Last);
            Output (Output'First + 4 + (I - Params'First)) := Params (I);
         end loop;
      end if;
      Length := Need;
      Stat := Ok;
   end Build_Command;

   procedure Parse_Command
     (Input        : Byte_Array;
      Op           : out Unsigned_16;
      Params_First : out Natural;
      Params_Last  : out Natural;
      Params_Len   : out Natural;
      Stat         : out Codec_Status)
   is
      Plen : Natural;
   begin
      Op := 0;
      Params_First := 0;
      Params_Last := 0;
      Params_Len := 0;
      if Input'Length < 4 then
         Stat := Incomplete;
         return;
      end if;
      if Input (Input'First) /= H4_Command then
         Stat := Malformed;
         return;
      end if;
      Op := Get_U16 (Input, Input'First + 1);
      Plen := Natural (Input (Input'First + 3));
      if Input'Length < 4 + Plen then
         Stat := Incomplete;
         Op := 0;
         return;
      end if;
      if Input'Length > 4 + Plen then
         Stat := Malformed;
         Op := 0;
         return;
      end if;
      Params_Len := Plen;
      if Plen > 0 then
         Params_First := Input'First + 4;
         Params_Last := Input'First + 3 + Plen;
      end if;
      Stat := Ok;
   end Parse_Command;

   procedure Parse_Event
     (Input        : Byte_Array;
      Code         : out Byte;
      Params_First : out Natural;
      Params_Last  : out Natural;
      Params_Len   : out Natural;
      Stat         : out Codec_Status)
   is
      Plen : Natural;
   begin
      Code := 0;
      Params_First := 0;
      Params_Last := 0;
      Params_Len := 0;
      if Input'Length < 3 then
         Stat := Incomplete;
         return;
      end if;
      if Input (Input'First) /= H4_Event then
         Stat := Malformed;
         return;
      end if;
      Code := Input (Input'First + 1);
      Plen := Natural (Input (Input'First + 2));
      if Input'Length < 3 + Plen then
         Stat := Incomplete;
         Code := 0;
         return;
      end if;
      if Input'Length > 3 + Plen then
         Stat := Malformed;
         Code := 0;
         return;
      end if;
      Params_Len := Plen;
      if Plen > 0 then
         Params_First := Input'First + 3;
         Params_Last := Input'First + 2 + Plen;
      end if;
      Stat := Ok;
   end Parse_Event;

   procedure Parse_Command_Complete
     (Input         : Byte_Array;
      Op            : out Unsigned_16;
      Status        : out Byte;
      Return_First  : out Natural;
      Return_Last   : out Natural;
      Return_Len    : out Natural;
      Stat          : out Codec_Status)
   is
      Code : Byte;
      PF, PL, Plen : Natural;
      St : Codec_Status;
   begin
      Op := 0;
      Status := 0;
      Return_First := 0;
      Return_Last := 0;
      Return_Len := 0;
      Parse_Event (Input, Code, PF, PL, Plen, St);
      if St /= Ok then
         Stat := St;
         return;
      end if;
      if Code /= Ev_Command_Complete then
         Stat := Malformed;
         return;
      end if;
      --  params: Num_Packets (1), Opcode (2), optional return
      if Plen < 3 then
         Stat := Malformed;
         return;
      end if;
      Op := Get_U16 (Input, PF + 1);
      if Plen = 3 then
         Status := 0;
         Stat := Ok;
         return;
      end if;
      Status := Input (PF + 3);
      Return_Len := Plen - 4;
      if Return_Len > 0 then
         Return_First := PF + 4;
         Return_Last := PL;
      end if;
      Stat := Ok;
   end Parse_Command_Complete;

   procedure Parse_LE_Connection_Complete
     (Input   : Byte_Array;
      Status  : out Byte;
      Handle  : out Unsigned_16;
      Role    : out Byte;
      Peer    : out BD_Addr;
      Stat    : out Codec_Status)
   is
      Code : Byte;
      PF, PL, Plen : Natural;
      St : Codec_Status;
   begin
      Status := 0;
      Handle := 0;
      Role := 0;
      Peer := No_Addr;
      Parse_Event (Input, Code, PF, PL, Plen, St);
      if St /= Ok then
         Stat := St;
         return;
      end if;
      if Code /= Ev_LE_Meta or else Plen < 19 then
         Stat := Malformed;
         return;
      end if;
      if Input (PF) /= LE_Connection_Complete then
         Stat := Malformed;
         return;
      end if;
      --  subevent, status, handle(2), role, peer_addr_type, peer(6),
      --  interval(2), latency(2), timeout(2), clock_accuracy
      Status := Input (PF + 1);
      Handle := Get_U16 (Input, PF + 2) and 16#0FFF#;
      Role := Input (PF + 4);
      for I in 0 .. 5 loop
         Peer (1 + I) := Input (PF + 6 + I);
      end loop;
      Stat := Ok;
   end Parse_LE_Connection_Complete;

   procedure Build_ACL
     (Output  : in out Byte_Array;
      Handle  : Unsigned_16;
      PB_Flag : Byte;
      Payload : Byte_Array;
      Length  : out Natural;
      Stat    : out Codec_Status)
   is
      Need : constant Natural := 5 + Payload'Length;
      HF   : Unsigned_16;
   begin
      Length := 0;
      if Output'Length < Need then
         Stat := No_Room;
         return;
      end if;
      HF := Handle or Shift_Left (Unsigned_16 (PB_Flag), 12);
      Output (Output'First) := H4_ACL;
      Put_U16 (Output, Output'First + 1, HF);
      Put_U16 (Output, Output'First + 3, Unsigned_16 (Payload'Length));
      if Payload'Length > 0 then
         for I in Payload'Range loop
            pragma Loop_Invariant
              (Output'First + 5 + (I - Payload'First) <= Output'Last);
            Output (Output'First + 5 + (I - Payload'First)) := Payload (I);
         end loop;
      end if;
      Length := Need;
      Stat := Ok;
   end Build_ACL;

   procedure Parse_ACL
     (Input         : Byte_Array;
      Handle        : out Unsigned_16;
      PB_Flag       : out Byte;
      BC_Flag       : out Byte;
      Payload_First : out Natural;
      Payload_Last  : out Natural;
      Payload_Len   : out Natural;
      Stat          : out Codec_Status)
   is
      HF   : Unsigned_16;
      Dlen : Natural;
   begin
      Handle := 0;
      PB_Flag := 0;
      BC_Flag := 0;
      Payload_First := 0;
      Payload_Last := 0;
      Payload_Len := 0;
      if Input'Length < 5 then
         Stat := Incomplete;
         return;
      end if;
      if Input (Input'First) /= H4_ACL then
         Stat := Malformed;
         return;
      end if;
      HF := Get_U16 (Input, Input'First + 1);
      Handle := HF and 16#0FFF#;
      PB_Flag := Byte (Shift_Right (HF, 12) and 3);
      BC_Flag := Byte (Shift_Right (HF, 14) and 3);
      Dlen := Natural (Get_U16 (Input, Input'First + 3));
      if Dlen > Max_ACL_Payload then
         Stat := Malformed;
         Handle := 0;
         return;
      end if;
      if Input'Length < 5 + Dlen then
         Stat := Incomplete;
         Handle := 0;
         return;
      end if;
      if Input'Length > 5 + Dlen then
         Stat := Malformed;
         Handle := 0;
         return;
      end if;
      Payload_Len := Dlen;
      if Dlen > 0 then
         Payload_First := Input'First + 5;
         Payload_Last := Input'First + 4 + Dlen;
      end if;
      Stat := Ok;
   end Parse_ACL;

   procedure Adv_Params_Connectable
     (Interval_Min : Unsigned_16;
      Interval_Max : Unsigned_16;
      Params       : out Byte_Array;
      Stat         : out Codec_Status)
   is
   begin
      Params := [others => 0];
      if Interval_Min < 16#0020# or else Interval_Max > 16#4000#
        or else Interval_Min > Interval_Max
      then
         Stat := Invalid;
         return;
      end if;
      --  Vol 4, Part E, 7.8.5: min, max, type, own addr type,
      --  peer addr type, peer addr (6), channel map, filter policy
      Put_U16 (Params, Params'First, Interval_Min);
      Put_U16 (Params, Params'First + 2, Interval_Max);
      Params (Params'First + 4) := 16#00#;  --  ADV_IND
      Params (Params'First + 5) := 16#00#;  --  public
      Params (Params'First + 6) := 16#00#;
      Params (Params'First + 13) := 16#07#; --  channels 37, 38, 39
      Params (Params'First + 14) := 16#00#; --  process scan/connect from any
      Stat := Ok;
   end Adv_Params_Connectable;
end Keel.BLE.HCI;
