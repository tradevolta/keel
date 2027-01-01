--  SPDX-License-Identifier: Apache-2.0
with Keel.BLE.HCI;    use Keel.BLE.HCI;
with Keel.BLE.AD;     use Keel.BLE.AD;
with Keel.BLE.ATT;    use Keel.BLE.ATT;
with Keel.BLE.L2CAP;  use Keel.BLE.L2CAP;
package body Keel.BLE.Peripheral is

   procedure Send_Cmd
     (P      : in out Peripheral_Handle;
      Op     : Unsigned_16;
      Params : Byte_Array;
      Stat   : out BLE_Status)
   is
      Pkt : Byte_Array (0 .. HCI.Max_Command_Packet - 1) := [others => 0];
      Len : Natural;
      St  : HCI.Codec_Status;
   begin
      Build_Command (Pkt, Op, Params, Len, St);
      if St /= HCI.Ok then
         Stat := Protocol_Error;
         return;
      end if;
      P.Transport.Send (Pkt (0 .. Len - 1), Stat);
      if Stat = Ok then
         P.Waiting := True;
      end if;
   end Send_Cmd;

   procedure Send_ATT
     (P : in out Peripheral_Handle; PDU : Byte_Array; Stat : out BLE_Status)
   is
      L2   : Byte_Array (0 .. 3 + PDU'Length) := [others => 0];
      ACL  : Byte_Array (0 .. 4 + L2'Length) := [others => 0];
      L2_N, ACL_N : Natural;
      St_L : L2CAP.Codec_Status;
      St_A : HCI.Codec_Status;
   begin
      Build (L2, CID_ATT, PDU, L2_N, St_L);
      if St_L /= L2CAP.Ok then
         Stat := Protocol_Error;
         return;
      end if;
      Build_ACL (ACL, P.Conn, 16#00#, L2 (0 .. L2_N - 1), ACL_N, St_A);
      if St_A /= HCI.Ok then
         Stat := Protocol_Error;
         return;
      end if;
      P.Transport.Send (ACL (0 .. ACL_N - 1), Stat);
   end Send_ATT;

   function UUID16_At (PDU : Byte_Array; First : Natural) return Unsigned_16 is
     (Unsigned_16 (PDU (First))
      or Shift_Left (Unsigned_16 (PDU (First + 1)), 8));

   function UUID128_Eq
     (PDU : Byte_Array; First : Natural; U : UUID_128) return Boolean
   is
   begin
      for I in 0 .. 15 loop
         if PDU (First + I) /= U (1 + I) then
            return False;
         end if;
      end loop;
      return True;
   end UUID128_Eq;

   procedure Handle_ATT
     (P : in out Peripheral_Handle; PDU : Byte_Array; Stat : out BLE_Status)
   is
      Op : Byte;
      St : ATT.Codec_Status;
      Outp : Byte_Array (0 .. 63) := [others => 0];
      Len : Natural;
      Client_MTU : Unsigned_16;
      Start_H, Last_H, Handle : Unsigned_16;
      UF, UL, ULen : Natural;
      VF, VL, VLen : Natural;
      Is_Cmd : Boolean;
      Err : Byte_Array (0 .. 4);
   begin
      Parse_Opcode (PDU, Op, St);
      if St /= ATT.Ok then
         Stat := Ok;
         return;
      end if;
      case Op is
         when Op_Exchange_MTU_Req =>
            Parse_Exchange_MTU_Req (PDU, Client_MTU, St);
            if St /= ATT.Ok then
               Build_Error (Err, Op, 0, Err_Invalid_PDU, Len, St);
               Send_ATT (P, Err (0 .. Len - 1), Stat);
               return;
            end if;
            P.MTU := Unsigned_16'Min (Client_MTU, 23);
            Build_Exchange_MTU_Rsp (Outp, 23, Len, St);
            Send_ATT (P, Outp (0 .. Len - 1), Stat);

         when Op_Read_By_Group_Type_Req =>
            Parse_Read_By_Group_Req
              (PDU, Start_H, Last_H, UF, UL, ULen, St);
            if St /= ATT.Ok then
               Build_Error (Err, Op, 0, Err_Invalid_PDU, Len, St);
               Send_ATT (P, Err (0 .. Len - 1), Stat);
               return;
            end if;
            if Start_H <= 1 and then Last_H >= 1
              and then ULen = 2
              and then UUID16_At (PDU, UF) = UUID_Primary_Service
            then
               declare
                  Val : Byte_Array (0 .. 15);
               begin
                  for I in 0 .. 15 loop
                     Val (I) := P.Service (1 + I);
                  end loop;
                  Build_Read_By_Group_Rsp (Outp, 1, 4, Val, Len, St);
                  Send_ATT (P, Outp (0 .. Len - 1), Stat);
               end;
            else
               Build_Error (Err, Op, Start_H, Err_Attr_Not_Found, Len, St);
               Send_ATT (P, Err (0 .. Len - 1), Stat);
            end if;

         when Op_Read_By_Type_Req =>
            Parse_Read_By_Type_Req
              (PDU, Start_H, Last_H, UF, UL, ULen, St);
            if St /= ATT.Ok then
               Build_Error (Err, Op, 0, Err_Invalid_PDU, Len, St);
               Send_ATT (P, Err (0 .. Len - 1), Stat);
               return;
            end if;
            if Start_H <= 2 and then Last_H >= 2
              and then ULen = 2
              and then UUID16_At (PDU, UF) = UUID_Characteristic
            then
               --  props (read), value handle 3, UUID 128
               declare
                  Val : Byte_Array (0 .. 18);
               begin
                  Val (0) := 16#02#;  --  Read
                  Val (1) := 3;
                  Val (2) := 0;
                  for I in 0 .. 15 loop
                     Val (3 + I) := P.Char_UUID (1 + I);
                  end loop;
                  Build_Read_By_Type_Rsp (Outp, 2, Val, Len, St);
                  Send_ATT (P, Outp (0 .. Len - 1), Stat);
               end;
            elsif Start_H <= 3 and then Last_H >= 3
              and then ULen = 16
              and then UUID128_Eq (PDU, UF, P.Char_UUID)
            then
               Build_Read_By_Type_Rsp
                 (Outp, 3, P.Value (0 .. P.Value_Len - 1), Len, St);
               Send_ATT (P, Outp (0 .. Len - 1), Stat);
            else
               Build_Error (Err, Op, Start_H, Err_Attr_Not_Found, Len, St);
               Send_ATT (P, Err (0 .. Len - 1), Stat);
            end if;

         when Op_Find_Info_Req =>
            Parse_Find_Info_Req (PDU, Start_H, Last_H, St);
            if St /= ATT.Ok then
               Build_Error (Err, Op, 0, Err_Invalid_PDU, Len, St);
               Send_ATT (P, Err (0 .. Len - 1), Stat);
               return;
            end if;
            --  Report 16-bit declarations in range; skip 128-bit value
            declare
               Pairs : Byte_Array (0 .. 15) := [others => 0];
               N : Natural := 0;
               procedure Add (H : Unsigned_16; U : Unsigned_16) is
               begin
                  if H >= Start_H and then H <= Last_H then
                     Pairs (N) := Byte (H and 16#FF#);
                     Pairs (N + 1) := Byte (Shift_Right (H, 8));
                     Pairs (N + 2) := Byte (U and 16#FF#);
                     Pairs (N + 3) := Byte (Shift_Right (U, 8));
                     N := N + 4;
                  end if;
               end Add;
            begin
               Add (1, UUID_Primary_Service);
               Add (2, UUID_Characteristic);
               Add (4, UUID_CCCD);
               if N = 0 then
                  Build_Error
                    (Err, Op, Start_H, Err_Attr_Not_Found, Len, St);
                  Send_ATT (P, Err (0 .. Len - 1), Stat);
               else
                  Build_Find_Info_Rsp_16 (Outp, Pairs (0 .. N - 1), Len, St);
                  Send_ATT (P, Outp (0 .. Len - 1), Stat);
               end if;
            end;

         when Op_Read_Req =>
            Parse_Read_Req (PDU, Handle, St);
            if St /= ATT.Ok then
               Build_Error (Err, Op, 0, Err_Invalid_PDU, Len, St);
               Send_ATT (P, Err (0 .. Len - 1), Stat);
               return;
            end if;
            if Handle = 3 then
               Build_Read_Rsp
                 (Outp, P.Value (0 .. P.Value_Len - 1), Len, St);
               Send_ATT (P, Outp (0 .. Len - 1), Stat);
            elsif Handle = 1 then
               declare
                  Val : Byte_Array (0 .. 15);
               begin
                  for I in 0 .. 15 loop
                     Val (I) := P.Service (1 + I);
                  end loop;
                  Build_Read_Rsp (Outp, Val, Len, St);
                  Send_ATT (P, Outp (0 .. Len - 1), Stat);
               end;
            elsif Handle = 4 then
               Build_Read_Rsp (Outp, [0 => 0, 1 => 0], Len, St);
               Send_ATT (P, Outp (0 .. Len - 1), Stat);
            else
               Build_Error (Err, Op, Handle, Err_Invalid_Handle, Len, St);
               Send_ATT (P, Err (0 .. Len - 1), Stat);
            end if;

         when Op_Write_Req | Op_Write_Cmd =>
            Parse_Write_Req (PDU, Handle, VF, VL, VLen, Is_Cmd, St);
            if St /= ATT.Ok then
               if Op = Op_Write_Req then
                  Build_Error (Err, Op, 0, Err_Invalid_PDU, Len, St);
                  Send_ATT (P, Err (0 .. Len - 1), Stat);
               else
                  Stat := Ok;
               end if;
               return;
            end if;
            if Handle = 4 then
               if not Is_Cmd then
                  Build_Write_Rsp (Outp, Len, St);
                  Send_ATT (P, Outp (0 .. Len - 1), Stat);
               else
                  Stat := Ok;
               end if;
            else
               if not Is_Cmd then
                  Build_Error
                    (Err, Op, Handle, Err_Write_Not_Permitted, Len, St);
                  Send_ATT (P, Err (0 .. Len - 1), Stat);
               else
                  Stat := Ok;
               end if;
            end if;

         when others =>
            Build_Error (Err, Op, 0, Err_Req_Not_Supported, Len, St);
            Send_ATT (P, Err (0 .. Len - 1), Stat);
      end case;
   end Handle_ATT;

   procedure Handle_Event
     (P : in out Peripheral_Handle; Packet : Byte_Array; Stat : out BLE_Status)
   is
      Code : Byte;
      PF, PL, Plen : Natural;
      St : HCI.Codec_Status;
      Op : Unsigned_16;
      Status : Byte;
      RF, RL, RLen : Natural;
      Handle : Unsigned_16;
      Role : Byte;
      Peer : BD_Addr;
   begin
      Parse_Event (Packet, Code, PF, PL, Plen, St);
      if St /= HCI.Ok then
         Stat := Protocol_Error;
         return;
      end if;
      if Code = Ev_Command_Complete then
         Parse_Command_Complete (Packet, Op, Status, RF, RL, RLen, St);
         if St /= HCI.Ok or else Status /= 0 then
            P.St := Failed;
            Stat := Io_Error;
            return;
         end if;
         if Op = Op_Read_BD_ADDR and then RLen >= 6 then
            for I in 0 .. 5 loop
               P.Addr (1 + I) := Packet (RF + I);
            end loop;
         end if;
         P.Waiting := False;
         P.Step := P.Step + 1;
         Stat := Ok;
         return;
      end if;
      if Code = Ev_LE_Meta then
         Parse_LE_Connection_Complete
           (Packet, Status, Handle, Role, Peer, St);
         if St = HCI.Ok and then Status = 0 then
            P.Conn := Handle;
            P.St := Connected;
         end if;
         Stat := Ok;
         return;
      end if;
      if Code = Ev_Disconnection_Complete then
         P.Conn := 0;
         P.St := Starting;
         P.Step := 7;  --  re-enable advertising
         P.Waiting := False;
         Stat := Ok;
         return;
      end if;
      Stat := Ok;
   end Handle_Event;

   procedure Handle_ACL
     (P : in out Peripheral_Handle; Packet : Byte_Array; Stat : out BLE_Status)
   is
      Handle : Unsigned_16;
      PB, BC : Byte;
      Pay_F, Pay_L, Pay_N : Natural;
      St : HCI.Codec_Status;
      CID : Unsigned_16;
      L2_F, L2_L, L2_N : Natural;
      St_L : L2CAP.Codec_Status;
   begin
      Parse_ACL (Packet, Handle, PB, BC, Pay_F, Pay_L, Pay_N, St);
      if St /= HCI.Ok or else Pay_N = 0 then
         Stat := Ok;
         return;
      end if;
      Parse (Packet (Pay_F .. Pay_L), CID, L2_F, L2_L, L2_N, St_L);
      if St_L /= L2CAP.Ok or else CID /= CID_ATT or else L2_N = 0 then
         Stat := Ok;
         return;
      end if;
      Handle_ATT (P, Packet (L2_F .. L2_L), Stat);
   end Handle_ACL;

   procedure Kick
     (P : in out Peripheral_Handle; Stat : out BLE_Status)
   is
      Empty : Byte_Array (1 .. 0);
      Mask8 : constant Byte_Array (0 .. 7) :=
        [16#FF#, 16#FF#, 16#FF#, 16#FF#, 16#FF#, 16#FF#, 16#FF#, 16#3F#];
      LE_Mask : constant Byte_Array (0 .. 7) :=
        [16#1F#, 0, 0, 0, 0, 0, 0, 0];
      Adv_P : Byte_Array (0 .. 14);
      St_A : HCI.Codec_Status;
      Payload : Byte_Array (0 .. 30) := [others => 0];
      Cur : AD.Cursor;
      St_D : AD.Codec_Status;
      Adv_Data : Byte_Array (0 .. 31);
      Enable : Byte_Array (0 .. 0);
   begin
      if P.Waiting then
         Stat := Ok;
         return;
      end if;
      case P.Step is
         when 0 =>
            Send_Cmd (P, Op_Reset, Empty, Stat);
         when 1 =>
            Send_Cmd (P, Op_Set_Event_Mask, Mask8, Stat);
         when 2 =>
            Send_Cmd (P, Op_LE_Set_Event_Mask, LE_Mask, Stat);
         when 3 =>
            Send_Cmd (P, Op_Read_BD_ADDR, Empty, Stat);
         when 4 =>
            Adv_Params_Connectable (16#00A0#, 16#00A0#, Adv_P, St_A);
            if St_A /= HCI.Ok then
               Stat := Invalid_Config;
               return;
            end if;
            Send_Cmd (P, Op_LE_Set_Adv_Parameters, Adv_P, Stat);
         when 5 =>
            Reset (Cur);
            Append_Flags
              (Payload, Cur,
               Flag_LE_General or Flag_BR_EDR_Not_Supp, St_D);
            if St_D = AD.Ok then
               Append_Name (Payload, Cur, P.Name (1 .. P.Name_Len), St_D);
            end if;
            if St_D /= AD.Ok then
               Stat := Invalid_Config;
               return;
            end if;
            Adv_Data (0) := Byte (Cur.Used);
            Adv_Data (1 .. 31) := Payload;
            Send_Cmd (P, Op_LE_Set_Adv_Data, Adv_Data, Stat);
         when 6 =>
            Reset (Cur);
            Append_UUID128 (Payload, Cur, P.Service, St_D);
            if St_D /= AD.Ok then
               Stat := Invalid_Config;
               return;
            end if;
            Adv_Data := [others => 0];
            Adv_Data (0) := Byte (Cur.Used);
            Adv_Data (1 .. 31) := Payload;
            Send_Cmd (P, Op_LE_Set_Scan_Rsp_Data, Adv_Data, Stat);
         when 7 =>
            Enable (0) := 1;
            Send_Cmd (P, Op_LE_Set_Advertise_Enable, Enable, Stat);
         when others =>
            if P.St = Starting then
               P.St := Advertising;
            end if;
            Stat := Ok;
      end case;
   end Kick;

   procedure Open
     (P               : in out Peripheral_Handle;
      Name            : String;
      Service         : UUID_128;
      Characteristic  : UUID_128;
      Value           : Byte_Array;
      Stat            : out BLE_Status)
   is
   begin
      if Name'Length = 0 or else Name'Length > 20 then
         Stat := Invalid_Config;
         return;
      end if;
      if Value'Length = 0 or else Value'Length > Max_Value then
         Stat := Invalid_Config;
         return;
      end if;
      if not P.Transport.Is_Open then
         P.Transport.Open (Stat);
         if Stat /= Ok then
            return;
         end if;
      end if;
      P.Name := [others => ' '];
      P.Name_Len := Name'Length;
      for I in Name'Range loop
         P.Name (1 + (I - Name'First)) := Name (I);
      end loop;
      P.Service := Service;
      P.Char_UUID := Characteristic;
      P.Value := [others => 0];
      P.Value_Len := Value'Length;
      for I in Value'Range loop
         P.Value (I - Value'First) := Value (I);
      end loop;
      P.Step := 0;
      P.Waiting := False;
      P.St := Starting;
      P.Conn := 0;
      P.MTU := 23;
      Stat := Ok;
   end Open;

   procedure Close (P : in out Peripheral_Handle; Stat : out BLE_Status) is
   begin
      P.St := Idle;
      P.Transport.Close (Stat);
   end Close;

   procedure Service (P : in out Peripheral_Handle; Stat : out BLE_Status) is
      Pkt : Byte_Array (0 .. Transport.Max_Packet - 1);
      Got : Natural;
      St  : BLE_Status;
   begin
      if P.St = Idle or else P.St = Failed then
         Stat := Not_Open;
         return;
      end if;
      P.Transport.Service (St);
      if St /= Ok then
         Stat := St;
         return;
      end if;
      loop
         P.Transport.Receive (Pkt, Got, St);
         exit when St /= Ok or else Got = 0;
         if Pkt (0) = H4_Event then
            Handle_Event (P, Pkt (0 .. Got - 1), St);
            if St /= Ok then
               Stat := St;
               return;
            end if;
         elsif Pkt (0) = H4_ACL then
            Handle_ACL (P, Pkt (0 .. Got - 1), St);
         end if;
      end loop;
      if P.St = Starting then
         Kick (P, Stat);
      else
         Stat := Ok;
      end if;
   end Service;

   function State_Of (P : Peripheral_Handle) return State is (P.St);
   function Address_Of (P : Peripheral_Handle) return BD_Addr is (P.Addr);
   function Value_Len_Of (P : Peripheral_Handle) return Natural is
     (P.Value_Len);
   function Value_Of (P : Peripheral_Handle) return Byte_Array is
     (P.Value (0 .. P.Value_Len - 1));

   procedure Set_Value
     (P : in out Peripheral_Handle; Value : Byte_Array; Stat : out BLE_Status)
   is
   begin
      if Value'Length = 0 or else Value'Length > Max_Value then
         Stat := Invalid_Config;
         return;
      end if;
      P.Value := [others => 0];
      P.Value_Len := Value'Length;
      for I in Value'Range loop
         P.Value (I - Value'First) := Value (I);
      end loop;
      Stat := Ok;
   end Set_Value;
end Keel.BLE.Peripheral;
