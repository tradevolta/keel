--  SPDX-License-Identifier: Apache-2.0
--  Keel.BLE codecs, AD structures, ATT PDUs, the fake HCI transport
--  and the spike peripheral: advertise, connect, discover, read.
with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line;
with Interfaces; use Interfaces;
with Keel.BLE; use Keel.BLE;
with Keel.BLE.HCI;
with Keel.BLE.AD;
with Keel.BLE.ATT;
with Keel.BLE.L2CAP;
with Keel.BLE.Fake;
with Keel.BLE.Peripheral; use Keel.BLE.Peripheral;

procedure Ble_Host is
   use type HCI.Codec_Status;
   use type AD.Codec_Status;
   use type ATT.Codec_Status;
   use type L2CAP.Codec_Status;
   Passed   : Natural := 0;
   Failures : Natural := 0;

   procedure Check (Name : String; OK : Boolean) is
   begin
      if OK then
         Passed := Passed + 1;
      else
         Failures := Failures + 1;
         Put_Line ("FAIL: " & Name);
      end if;
   end Check;

   procedure Codec_Cases is
      Out_Buf : Byte_Array (0 .. 63) := [others => 0];
      Len : Natural;
      St : HCI.Codec_Status;
      Op : Unsigned_16;
      PF, PL, Plen : Natural;
      Code : Byte;
      Status : Byte;
      RF, RL, RLen : Natural;
      Handle : Unsigned_16;
      PB, BC : Byte;
      Params : constant Byte_Array (0 .. 0) := [0 => 1];
      Adv : Byte_Array (0 .. 14);
      ACL : Byte_Array (0 .. 31) := [others => 0];
      Pay : constant Byte_Array (0 .. 3) := [1, 2, 3, 4];
      Empty : Byte_Array (1 .. 0);
   begin
      Check ("opcode reset", HCI.Opcode (16#03#, 16#003#) = 16#0C03#);
      HCI.Build_Command (Out_Buf, HCI.Op_Reset, Empty, Len, St);
      Check ("build reset", St = HCI.Ok and then Len = 4
             and then Out_Buf (0) = HCI.H4_Command
             and then Out_Buf (1) = 16#03#
             and then Out_Buf (2) = 16#0C#
             and then Out_Buf (3) = 0);
      HCI.Parse_Command (Out_Buf (0 .. Len - 1), Op, PF, PL, Plen, St);
      Check ("parse reset", St = HCI.Ok and then Op = HCI.Op_Reset
             and then Plen = 0);

      HCI.Build_Command
        (Out_Buf, HCI.Op_LE_Set_Advertise_Enable, Params, Len, St);
      HCI.Parse_Command (Out_Buf (0 .. Len - 1), Op, PF, PL, Plen, St);
      Check ("parse adv enable", St = HCI.Ok
             and then Op = HCI.Op_LE_Set_Advertise_Enable
             and then Plen = 1 and then Out_Buf (PF) = 1);

      HCI.Parse_Command ([0 => 16#02#, 1 => 0, 2 => 0, 3 => 0],
                         Op, PF, PL, Plen, St);
      Check ("command bad type", St = HCI.Malformed);

      HCI.Parse_Command ([0 => HCI.H4_Command, 1 => 16#03#],
                         Op, PF, PL, Plen, St);
      Check ("command incomplete", St = HCI.Incomplete);

      declare
         Ev : constant Byte_Array :=
           [HCI.H4_Event, HCI.Ev_Command_Complete, 4, 1,
            16#03#, 16#0C#, 0];
      begin
         HCI.Parse_Event (Ev, Code, PF, PL, Plen, St);
         Check ("event complete", St = HCI.Ok
                and then Code = HCI.Ev_Command_Complete
                and then Plen = 4);
         HCI.Parse_Command_Complete
           (Ev, Op, Status, RF, RL, RLen, St);
         Check ("cc reset", St = HCI.Ok and then Op = HCI.Op_Reset
                and then Status = 0 and then RLen = 0);
      end;

      HCI.Adv_Params_Connectable (16#00A0#, 16#00A0#, Adv, St);
      Check ("adv params", St = HCI.Ok and then Adv (4) = 0
             and then Adv (13) = 7);
      HCI.Adv_Params_Connectable (16#0010#, 16#00A0#, Adv, St);
      Check ("adv params reject", St = HCI.Invalid);

      HCI.Build_ACL (ACL, 16#0001#, 2, Pay, Len, St);
      Check ("build acl", St = HCI.Ok and then Len = 9);
      HCI.Parse_ACL
        (ACL (0 .. Len - 1), Handle, PB, BC, PF, PL, Plen, St);
      Check ("parse acl", St = HCI.Ok and then Handle = 1
             and then PB = 2 and then Plen = 4
             and then ACL (PF) = 1 and then ACL (PL) = 4);
   end Codec_Cases;

   procedure AD_Cases is
      Payload : Byte_Array (0 .. 30) := [others => 0];
      C : AD.Cursor;
      St : AD.Codec_Status;
      Off : Natural := 0;
      Typ : Byte;
      DF, DL, DLen : Natural;
      UUID : constant UUID_128 :=
        [16#FB#, 16#34#, 16#9B#, 16#5F#, 16#80#, 16#00#, 16#00#, 16#80#,
         16#00#, 16#40#, 16#01#, 16#00#, 16#6C#, 16#65#, 16#65#, 16#6B#];
   begin
      AD.Reset (C);
      AD.Append_Flags
        (Payload, C, AD.Flag_LE_General or AD.Flag_BR_EDR_Not_Supp, St);
      Check ("ad flags", St = AD.Ok and then C.Used = 3
             and then Payload (0) = 2
             and then Payload (1) = AD.AD_Flags
             and then Payload (2) = 16#06#);
      AD.Append_Name (Payload, C, "Keel-BLE", St);
      Check ("ad name", St = AD.Ok and then C.Used = 3 + 2 + 8);
      AD.Append_UUID128 (Payload, C, UUID, St);
      Check ("ad uuid128", St = AD.Ok);

      AD.Next (Payload, C.Used, Off, Typ, DF, DL, DLen, St);
      Check ("ad next flags", St = AD.Ok and then Typ = AD.AD_Flags
             and then DLen = 1);
      AD.Next (Payload, C.Used, Off, Typ, DF, DL, DLen, St);
      Check ("ad next name", St = AD.Ok
             and then Typ = AD.AD_Complete_Name
             and then DLen = 8);

      AD.Reset (C);
      AD.Append_Name (Payload, C, "", St);
      Check ("ad empty name", St = AD.Invalid);

      AD.Reset (C);
      for I in 1 .. 12 loop
         AD.Append_Flags (Payload, C, 6, St);
      end loop;
      Check ("ad full", St = AD.No_Room);
   end AD_Cases;

   procedure ATT_Cases is
      Out_Buf : Byte_Array (0 .. 63) := [others => 0];
      Len : Natural;
      St : ATT.Codec_Status;
      MTU : Unsigned_16;
      Start_H, Last_H, Handle : Unsigned_16;
      UF, UL, ULen : Natural;
      Op : Byte;
      Req : Byte_Array (0 .. 2);
      RBT : Byte_Array (0 .. 6);
   begin
      Req := [ATT.Op_Exchange_MTU_Req, 23, 0];
      ATT.Parse_Exchange_MTU_Req (Req, MTU, St);
      Check ("mtu req", St = ATT.Ok and then MTU = 23);
      ATT.Build_Exchange_MTU_Rsp (Out_Buf, 23, Len, St);
      Check ("mtu rsp", St = ATT.Ok and then Len = 3
             and then Out_Buf (0) = ATT.Op_Exchange_MTU_Rsp);

      RBT := [ATT.Op_Read_By_Group_Type_Req, 1, 0, 16#FF#, 16#FF#,
              16#00#, 16#28#];
      ATT.Parse_Read_By_Group_Req
        (RBT, Start_H, Last_H, UF, UL, ULen, St);
      Check ("read by group", St = ATT.Ok and then Start_H = 1
             and then Last_H = 16#FFFF# and then ULen = 2);

      declare
         Val : constant Byte_Array := [0 => 16#11#, 1 => 16#22#];
      begin
         ATT.Build_Read_By_Group_Rsp (Out_Buf, 1, 4, Val, Len, St);
         Check ("group rsp", St = ATT.Ok and then Len = 8
                and then Out_Buf (1) = 6);
         ATT.Build_Read_Rsp (Out_Buf, Val, Len, St);
         Check ("read rsp", St = ATT.Ok and then Len = 3);
      end;

      ATT.Parse_Opcode ([0 => ATT.Op_Read_Req], Op, St);
      Check ("opcode", St = ATT.Ok and then Op = ATT.Op_Read_Req);

      ATT.Build_Error
        (Out_Buf, ATT.Op_Read_Req, 9, ATT.Err_Invalid_Handle, Len, St);
      Check ("error pdu", St = ATT.Ok and then Len = 5
             and then Out_Buf (4) = ATT.Err_Invalid_Handle);

      ATT.Parse_Read_Req
        ([0 => ATT.Op_Read_Req, 1 => 3, 2 => 0], Handle, St);
      Check ("read req", St = ATT.Ok and then Handle = 3);

      ATT.Build_Write_Rsp (Out_Buf, Len, St);
      Check ("write rsp", St = ATT.Ok and then Len = 1);
   end ATT_Cases;

   procedure L2CAP_Cases is
      Out_Buf : Byte_Array (0 .. 31) := [others => 0];
      Len : Natural;
      St : L2CAP.Codec_Status;
      CID : Unsigned_16;
      PF, PL, Plen : Natural;
      Pay : constant Byte_Array :=
        [0 => ATT.Op_Read_Req, 1 => 3, 2 => 0];
   begin
      L2CAP.Build (Out_Buf, L2CAP.CID_ATT, Pay, Len, St);
      Check ("l2cap build", St = L2CAP.Ok and then Len = 7
             and then Out_Buf (2) = 4);
      L2CAP.Parse (Out_Buf (0 .. Len - 1), CID, PF, PL, Plen, St);
      Check ("l2cap parse", St = L2CAP.Ok
             and then CID = L2CAP.CID_ATT
             and then Plen = 3
             and then Out_Buf (PF) = ATT.Op_Read_Req);
   end L2CAP_Cases;

   procedure Fake_And_Peripheral is
      Ctrl : aliased Fake.Fake_Handle;
      Per  : Peripheral_Handle (Ctrl'Access);
      St   : BLE_Status;
      Svc  : constant UUID_128 :=
        [16#FB#, 16#34#, 16#9B#, 16#5F#, 16#80#, 16#00#, 16#00#, 16#80#,
         16#00#, 16#40#, 16#01#, 16#00#, 16#6C#, 16#65#, 16#65#, 16#6B#];
      Chr  : constant UUID_128 :=
        [16#FB#, 16#34#, 16#9B#, 16#5F#, 16#80#, 16#00#, 16#00#, 16#80#,
         16#00#, 16#40#, 16#02#, 16#00#, 16#6C#, 16#65#, 16#65#, 16#6B#];
      Val  : constant Byte_Array :=
        [Character'Pos ('K'), Character'Pos ('e'), Character'Pos ('e'),
         Character'Pos ('l')];
      Steps : Natural := 0;
      L2 : Byte_Array (0 .. 31) := [others => 0];
      L2_N : Natural;
      St_L : L2CAP.Codec_Status;
      Last : Byte_Array (0 .. 259);
      Last_N : Natural;
   begin
      Ctrl.Open (St);
      Check ("fake open", St = Ok);
      Open (Per, "Keel-BLE", Svc, Chr, Val, St);
      Check ("periph open", St = Ok);
      while State_Of (Per) = Starting and then Steps < 40 loop
         Service (Per, St);
         Steps := Steps + 1;
      end loop;
      Check ("advertising", State_Of (Per) = Advertising
             and then Fake.Is_Advertising (Ctrl));
      Check ("adv has name", Fake.Adv_Used_Of (Ctrl) > 3);
      Check ("bd addr", Address_Of (Per) (1) = 16#02#);

      Fake.Inject_Connection (Ctrl, St);
      Check ("inject conn", St = Ok);
      Service (Per, St);
      Check ("connected", State_Of (Per) = Connected);

      declare
         PDU : constant Byte_Array := [ATT.Op_Read_Req, 3, 0];
      begin
         L2CAP.Build (L2, L2CAP.CID_ATT, PDU, L2_N, St_L);
         Fake.Inject_ACL (Ctrl, L2 (0 .. L2_N - 1), St);
         Service (Per, St);
         Last_N := Fake.Last_ACL_Len_Of (Ctrl);
         Last := Fake.Last_ACL_Of (Ctrl);
         Check ("att read rsp", Last_N >= 5
                and then Last (4) = ATT.Op_Read_Rsp
                and then Last (5) = Character'Pos ('K'));
      end;

      declare
         PDU : constant Byte_Array :=
           [ATT.Op_Read_By_Group_Type_Req, 1, 0, 16#FF#, 16#FF#,
            16#00#, 16#28#];
      begin
         L2CAP.Build (L2, L2CAP.CID_ATT, PDU, L2_N, St_L);
         Fake.Inject_ACL (Ctrl, L2 (0 .. L2_N - 1), St);
         Service (Per, St);
         Last_N := Fake.Last_ACL_Len_Of (Ctrl);
         Last := Fake.Last_ACL_Of (Ctrl);
         Check ("gatt discover", Last_N >= 6
                and then Last (4) = ATT.Op_Read_By_Group_Type_Rsp);
      end;
   end Fake_And_Peripheral;
begin
   Codec_Cases;
   AD_Cases;
   ATT_Cases;
   L2CAP_Cases;
   Fake_And_Peripheral;
   Put_Line (Natural'Image (Passed) & " passed,"
             & Natural'Image (Failures) & " failed");
   if Failures > 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Ble_Host;
