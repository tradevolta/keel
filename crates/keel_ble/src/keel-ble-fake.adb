--  SPDX-License-Identifier: Apache-2.0
with Keel.BLE.HCI; use Keel.BLE.HCI;
with Keel.BLE.Transport; use Keel.BLE.Transport;

package body Keel.BLE.Fake is

   procedure Enqueue
     (T : in out Fake_Handle; Packet : Byte_Array; Stat : out BLE_Status)
   is
      Slot_I : Natural;
   begin
      if Packet'Length = 0
        or else Packet'Length > Keel.BLE.Transport.Max_Packet
      then
         Stat := Invalid_Config;
         return;
      end if;
      if T.Count >= Depth then
         Stat := No_Resources;
         return;
      end if;
      Slot_I := (T.Head + T.Count) mod Depth;
      T.Q (Slot_I).Len := Packet'Length;
      T.Q (Slot_I).Data := [others => 0];
      for I in Packet'Range loop
         T.Q (Slot_I).Data (I - Packet'First) := Packet (I);
      end loop;
      T.Count := T.Count + 1;
      Stat := Ok;
   end Enqueue;

   procedure Reply_Complete
     (T      : in out Fake_Handle;
      Op     : Unsigned_16;
      Return_Params : Byte_Array;
      Stat   : out BLE_Status)
   is
      --  H4 event: 04 0E plen | ncmd=1 | opcode | status | rest
      Plen : constant Natural := 4 + Return_Params'Length;
      Ev   : Byte_Array (0 .. 2 + Plen);
   begin
      Ev (0) := H4_Event;
      Ev (1) := Ev_Command_Complete;
      Ev (2) := Byte (Plen);
      Ev (3) := 1;
      Ev (4) := Byte (Op and 16#FF#);
      Ev (5) := Byte (Shift_Right (Op, 8) and 16#FF#);
      Ev (6) := 0;  --  success
      if Return_Params'Length > 0 then
         for I in Return_Params'Range loop
            Ev (7 + (I - Return_Params'First)) := Return_Params (I);
         end loop;
      end if;
      Enqueue (T, Ev, Stat);
   end Reply_Complete;

   overriding procedure Open
     (T : in out Fake_Handle; Stat : out BLE_Status)
   is
   begin
      if Open_Flag (T) then
         Stat := In_Use;
         return;
      end if;
      Mark_Open (T, True);
      T.Head := 0;
      T.Count := 0;
      T.Advertising := False;
      T.Connected := False;
      T.Adv_Used := 0;
      T.Commands := 0;
      T.Last_ACL_N := 0;
      Stat := Ok;
   end Open;

   overriding procedure Close
     (T : in out Fake_Handle; Stat : out BLE_Status)
   is
   begin
      Mark_Open (T, False);
      T.Count := 0;
      T.Advertising := False;
      T.Connected := False;
      Stat := Ok;
   end Close;

   overriding procedure Send
     (T : in out Fake_Handle; Packet : Byte_Array; Stat : out BLE_Status)
   is
      Op : Unsigned_16;
      PF, PL, Plen : Natural;
      St : HCI.Codec_Status;
      Empty : Byte_Array (1 .. 0);
      Addr_Bytes : Byte_Array (0 .. 5);
   begin
      if not Open_Flag (T) then
         Stat := Not_Open;
         return;
      end if;
      if Packet'Length = 0 then
         Stat := Invalid_Config;
         return;
      end if;
      if Packet (Packet'First) = H4_ACL then
         declare
            Handle : Unsigned_16;
            PB, BC : Byte;
            Pay_F, Pay_L, Pay_N : Natural;
         begin
            Parse_ACL (Packet, Handle, PB, BC, Pay_F, Pay_L, Pay_N, St);
            if St /= HCI.Ok then
               Stat := Protocol_Error;
               return;
            end if;
            T.Last_ACL_N := Pay_N;
            T.Last_ACL := [others => 0];
            if Pay_N > 0 then
               for I in 0 .. Pay_N - 1 loop
                  T.Last_ACL (I) := Packet (Pay_F + I);
               end loop;
            end if;
            Stat := Ok;
            return;
         end;
      end if;
      Parse_Command (Packet, Op, PF, PL, Plen, St);
      if St /= HCI.Ok then
         Stat := Protocol_Error;
         return;
      end if;
      T.Last_Op := Op;
      T.Commands := T.Commands + 1;
      if Op = Op_Read_BD_ADDR then
         for I in 0 .. 5 loop
            Addr_Bytes (I) := T.Addr (1 + I);
         end loop;
         Reply_Complete (T, Op, Addr_Bytes, Stat);
         return;
      end if;
      if Op = Op_LE_Set_Adv_Data and then Plen >= 1 then
         declare
            N : constant Natural := Natural (Packet (PF));
         begin
            T.Adv := [others => 0];
            T.Adv_Used := 0;
            if N > 0 and then N <= 31 and then Plen >= 1 + N then
               T.Adv_Used := N;
               for I in 0 .. N - 1 loop
                  T.Adv (I) := Packet (PF + 1 + I);
               end loop;
            end if;
         end;
      end if;
      if Op = Op_LE_Set_Advertise_Enable and then Plen >= 1 then
         T.Advertising := Packet (PF) /= 0;
      end if;
      if Op = Op_Reset then
         T.Advertising := False;
         T.Connected := False;
      end if;
      Reply_Complete (T, Op, Empty, Stat);
   end Send;

   overriding procedure Receive
     (T : in out Fake_Handle; Packet : out Byte_Array; Got : out Natural;
      Stat : out BLE_Status)
   is
   begin
      Got := 0;
      Packet := [others => 0];
      if not Open_Flag (T) then
         Stat := Not_Open;
         return;
      end if;
      if T.Count = 0 then
         Stat := Ok;
         return;
      end if;
      if Packet'Length < T.Q (T.Head).Len then
         Stat := Protocol_Error;
         return;
      end if;
      Got := T.Q (T.Head).Len;
      for I in 0 .. Got - 1 loop
         Packet (Packet'First + I) := T.Q (T.Head).Data (I);
      end loop;
      T.Head := (T.Head + 1) mod Depth;
      T.Count := T.Count - 1;
      Stat := Ok;
   end Receive;

   overriding procedure Service
     (T : in out Fake_Handle; Stat : out BLE_Status)
   is
   begin
      if not Open_Flag (T) then
         Stat := Not_Open;
         return;
      end if;
      Stat := Ok;
   end Service;

   function Is_Advertising (T : Fake_Handle) return Boolean is
     (T.Advertising);

   function Adv_Data_Of (T : Fake_Handle) return Byte_Array is
     (T.Adv);

   function Adv_Used_Of (T : Fake_Handle) return Natural is
     (T.Adv_Used);

   function Last_Opcode_Of (T : Fake_Handle) return Unsigned_16 is
     (T.Last_Op);

   function Commands_Of (T : Fake_Handle) return Natural is
     (T.Commands);

   procedure Inject_Connection
     (T : in out Fake_Handle; Stat : out BLE_Status)
   is
      --  LE Meta, Connection Complete, 19 param octets
      Ev : Byte_Array (0 .. 21);
   begin
      if not Open_Flag (T) then
         Stat := Not_Open;
         return;
      end if;
      if not T.Advertising then
         Stat := Not_Ready;
         return;
      end if;
      Ev := [others => 0];
      Ev (0) := H4_Event;
      Ev (1) := Ev_LE_Meta;
      Ev (2) := 19;
      Ev (3) := LE_Connection_Complete;
      Ev (4) := 0;  --  status
      Ev (5) := 1;  --  handle lo
      Ev (6) := 0;
      Ev (7) := 1;  --  peripheral role
      Ev (8) := 0;  --  peer public
      Ev (9) := 16#AA#;
      Ev (10) := 16#BB#;
      Ev (11) := 16#CC#;
      Ev (12) := 16#DD#;
      Ev (13) := 16#EE#;
      Ev (14) := 16#FF#;
      Ev (15) := 16#18#;  --  interval 30 ms
      Ev (16) := 0;
      T.Advertising := False;
      T.Connected := True;
      Enqueue (T, Ev, Stat);
   end Inject_Connection;

   procedure Inject_ACL
     (T : in out Fake_Handle; Payload : Byte_Array; Stat : out BLE_Status)
   is
      Pkt : Byte_Array (0 .. 4 + Payload'Length);
      Len : Natural;
      St  : HCI.Codec_Status;
   begin
      if not Open_Flag (T) then
         Stat := Not_Open;
         return;
      end if;
      if not T.Connected then
         Stat := Not_Ready;
         return;
      end if;
      Build_ACL (Pkt, 16#0001#, 16#02#, Payload, Len, St);
      if St /= HCI.Ok then
         Stat := Protocol_Error;
         return;
      end if;
      Enqueue (T, Pkt (0 .. Len - 1), Stat);
   end Inject_ACL;

   function Last_ACL_Of (T : Fake_Handle) return Byte_Array is
      R : Byte_Array (0 .. Keel.BLE.Transport.Max_Packet - 1);
   begin
      for I in R'Range loop
         R (I) := T.Last_ACL (I);
      end loop;
      return R;
   end Last_ACL_Of;

   function Last_ACL_Len_Of (T : Fake_Handle) return Natural is
     (T.Last_ACL_N);
end Keel.BLE.Fake;
