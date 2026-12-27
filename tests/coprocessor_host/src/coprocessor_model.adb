--  SPDX-License-Identifier: Apache-2.0
with Keel.Net.Coprocessor_Commands; use Keel.Net.Coprocessor_Commands;
with Keel.Net.Coprocessor_Frames;   use Keel.Net.Coprocessor_Frames;

package body Coprocessor_Model is
   use Keel.Net;
   use type Keel.Bus.SPI.Byte;

   Max_Wire : constant := 512;

   type Slot_Rec is record
      Opened : Boolean := False;
      Kind   : Byte := 0;
      Connected : Boolean := False;
      Wire   : Byte_Array (0 .. Max_Wire - 1) := [others => 0];
      Wire_Len : Natural := 0;
   end record;
   type Slot_Array is array (1 .. 8) of Slot_Rec;

   In_Buf  : Byte_Array (0 .. Max_Frame - 1) := [others => 0];
   In_Len  : Natural := 0;
   Out_Buf : Byte_Array (0 .. Max_Frame - 1) := [others => 0];
   Out_Len : Natural := 0;
   Out_Pos : Natural := 0;
   Ready   : Boolean := False;
   Frames  : Natural := 0;
   Last_Cmd : Unsigned_16 := 0;
   Last_Seq : Unsigned_16 := 0;
   Last_Rsp : Frame;
   Have_Rsp : Boolean := False;

   CRC_Bad, Drop_Reply, Truncate, Bad_Ver : Boolean := False;
   Partial : Natural := 0;

   Addr : IPv4_Address := [192, 168, 4, 2];
   Slots : Slot_Array;

   M_Started : Boolean := False;
   M_EP : Unsigned_16 := 0;
   M_CL : Unsigned_32 := 0;
   M_AT : Unsigned_32 := 0;
   M_Val : Byte_Array (0 .. Max_Attr - 1) := [others => 0];
   M_Len : Natural := 0;

   Pending_Event : Frame;
   Have_Event : Boolean := False;
   Event_Seq : Unsigned_16 := 100;

   procedure Prepare (F : Frame) is
      St : Net_Status;
   begin
      Encode (F, Out_Buf, Out_Len, St);
      if St /= Ok then
         Out_Len := 0;
      end if;
      if CRC_Bad and then Out_Len >= 2 then
         Out_Buf (Out_Len - 1) := Out_Buf (Out_Len - 1) xor 16#FF#;
      end if;
      if Bad_Ver and then Out_Len >= 2 then
         Out_Buf (1) := 99;
      end if;
      if Truncate and then Out_Len > 4 then
         Out_Len := 4;
      end if;
      if Partial > 0 and then Partial < Out_Len then
         for I in Partial .. Out_Len - 1 loop
            Out_Buf (I) := 0;
         end loop;
      end if;
      Out_Pos := 0;
      Ready := Out_Len > 0 and then not Drop_Reply;
      if Drop_Reply then
         Out_Len := 0;
         Ready := False;
      end if;
   end Prepare;

   procedure Prepare_Event (Cmd : Unsigned_16; P : Payload_Buffer;
                            L : Payload_Length) is
   begin
      Pending_Event :=
        (Kind => Event, Seq => Event_Seq, Command => Cmd,
         Length => L, Payload => P);
      Event_Seq := Event_Seq + 1;
      Have_Event := True;
      Prepare (Pending_Event);
   end Prepare_Event;

   procedure Reply_With (Req : Frame; Kind : Frame_Type;
                         P : Payload_Buffer; L : Payload_Length) is
      F : Frame;
   begin
      F := (Kind => Kind, Seq => Req.Seq, Command => Req.Command,
            Length => L, Payload => P);
      Last_Rsp := F;
      Have_Rsp := True;
      if Have_Event then
         --  Reply first; event waits
         Prepare (F);
      else
         Prepare (F);
      end if;
   end Reply_With;

   procedure Handle (Req : Frame) is
      P : Payload_Buffer := [others => 0];
      L : Payload_Length := 0;
      Info : Hello_Info;
      Net : Net_Info;
      Slot, Kind : Byte;
      Port : Port_Number;
      To : IPv4_Address;
      First, Last : Natural;
      Ok : Boolean;
      EP : Unsigned_16;
      CL, Attr : Unsigned_32;
   begin
      Last_Cmd := Req.Command;
      if Req.Kind = Ack then
         Have_Event := False;
         Ready := False;
         Out_Len := 0;
         return;
      end if;
      if Req.Kind /= Request then
         return;
      end if;
      if Have_Rsp and then Req.Seq = Last_Seq then
         Prepare (Last_Rsp);
         return;
      end if;
      Last_Seq := Req.Seq;

      if Req.Command = Hello then
         Info := (others => <>);
         Put_Hello (P, L, Info);
         Reply_With (Req, Response, P, L);
      elsif Req.Command = Ping then
         Reply_With (Req, Response, P, 0);
      elsif Req.Command = Reset then
         Reply_With (Req, Response, P, 0);
         Power_On;
      elsif Req.Command = Cmd_Net_Status then
         Net := (Link => 2, Address => Addr,
                 Netmask => [255, 255, 255, 0],
                 Gateway => [192, 168, 4, 1]);
         Put_Net (P, L, Net);
         Reply_With (Req, Response, P, L);
      elsif Req.Command = Provision_WiFi then
         Reply_With (Req, Response, P, 0);
         Net := (Link => 2, Address => Addr,
                 Netmask => [255, 255, 255, 0],
                 Gateway => [192, 168, 4, 1]);
         Put_Net (P, L, Net);
         Prepare_Event (Net_Up, P, L);
      elsif Req.Command = Sock_Open then
         Get_Sock_Open (Req.Payload, Req.Length, Slot, Kind, Port, Ok);
         if Ok then
            Slots (Natural (Slot)).Opened := True;
            Slots (Natural (Slot)).Kind := Kind;
            if Kind = 1 then
               Slots (Natural (Slot)).Connected := True;
            end if;
         end if;
         Reply_With (Req, (if Ok then Response else Nak), P, 0);
      elsif Req.Command = Sock_Connect then
         Get_Sock_Connect (Req.Payload, Req.Length, Slot, To, Port, Ok);
         Reply_With (Req, (if Ok then Response else Nak), P, 0);
      elsif Req.Command = Sock_Listen then
         Reply_With (Req, Response, P, 0);
      elsif Req.Command = Sock_Send then
         Get_Sock_Send (Req.Payload, Req.Length, Slot, First, Last, Ok);
         if Ok then
            declare
               S : Slot_Rec renames Slots (Natural (Slot));
               N : constant Natural :=
                 (if Last >= First then Last - First + 1 else 0);
            begin
               for I in 0 .. N - 1 loop
                  exit when S.Wire_Len >= Max_Wire;
                  S.Wire (S.Wire_Len) := Req.Payload (First + I);
                  S.Wire_Len := S.Wire_Len + 1;
               end loop;
            end;
         end if;
         Reply_With (Req, (if Ok then Response else Nak), P, 0);
      elsif Req.Command = Sock_Close then
         Get_Slot (Req.Payload, Req.Length, Slot, Ok);
         if Ok then
            Slots (Natural (Slot)) := (others => <>);
         end if;
         Reply_With (Req, Response, P, 0);
      elsif Req.Command = UDP_Send_To then
         Reply_With (Req, Response, P, 0);
      elsif Req.Command = Matter_Start then
         M_Started := True;
         Reply_With (Req, Response, P, 0);
      elsif Req.Command = Matter_Set_Attribute then
         Get_Matter_Attr (Req.Payload, Req.Length, EP, CL, Attr,
                          First, Last, Ok);
         if Ok then
            M_EP := EP;
            M_CL := CL;
            M_AT := Attr;
            M_Len := (if Last >= First then Last - First + 1 else 0);
            for I in 0 .. M_Len - 1 loop
               M_Val (I) := Req.Payload (First + I);
            end loop;
         end if;
         Reply_With (Req, (if Ok then Response else Nak), P, 0);
      elsif Req.Command = Matter_Get_Attribute then
         Get_Matter_Attr (Req.Payload, Req.Length, EP, CL, Attr,
                          First, Last, Ok);
         Put_Matter_Attr (P, L, M_EP, M_CL, M_AT, M_Val (0 .. M_Len - 1));
         Reply_With (Req, Response, P, L);
      elsif Req.Command = Matter_Open_Commissioning
        or else Req.Command = Matter_Factory_Reset
      then
         Reply_With (Req, Response, P, 0);
      else
         Reply_With (Req, Nak, P, 0);
      end if;
   end Handle;

   procedure Finish_Transaction is
      F : Frame;
      Consumed : Natural;
      St : Decode_Status;
      Slice : Byte_Array (0 .. Max_Frame - 1) := [others => 0];
   begin
      if In_Len = 0 then
         return;
      end if;
      for I in 0 .. In_Len - 1 loop
         Slice (I) := In_Buf (I);
      end loop;
      Decode (Slice, F, Consumed, St);
      if St = Ok then
         Frames := Frames + 1;
         Handle (F);
      end if;
      In_Len := 0;
   end Finish_Transaction;

   procedure Acquire (D : in out Chip; Stat : out Keel.Status) is
      pragma Unreferenced (D);
   begin
      In_Len := 0;
      Out_Pos := 0;
      Stat := Keel.Ok;
   end Acquire;

   procedure Release (D : in out Chip) is
      pragma Unreferenced (D);
   begin
      Finish_Transaction;
   end Release;

   procedure Write (D : in out Chip; Data : Keel.Bus.SPI.Byte_Array) is
      pragma Unreferenced (D);
      Tmp : Keel.Bus.SPI.Byte_Array := Data;
   begin
      Exchange (D, Tmp);
   end Write;

   procedure Exchange (D : in out Chip; Data : in out Keel.Bus.SPI.Byte_Array)
   is
      pragma Unreferenced (D);
   begin
      for I in Data'Range loop
         if In_Len <= In_Buf'Last then
            In_Buf (In_Len) := Byte (Data (I));
            In_Len := In_Len + 1;
         end if;
         if Out_Pos < Out_Len then
            Data (I) := Keel.Bus.SPI.Byte (Out_Buf (Out_Pos));
            Out_Pos := Out_Pos + 1;
            if Out_Pos >= Out_Len then
               --  Frame shifted out; do not replay it on the next
               --  clock (the Ack arrives on that transfer).
               Ready := False;
            end if;
         else
            Data (I) := 0;
         end if;
      end loop;
   end Exchange;

   procedure Start_Stream
     (D : in out Chip; From : Keel.DMA.Region; Count : Positive;
      Stat : out Keel.Status)
   is
      pragma Unreferenced (D, From, Count);
   begin
      Stat := Keel.Not_Supported;
   end Start_Stream;

   procedure Finish_Stream (D : in out Chip; Done : out Keel.DMA.Receipt) is
   begin
      Done := D.Pending;
   end Finish_Stream;

   procedure Power_On is
   begin
      In_Len := 0;
      Out_Len := 0;
      Out_Pos := 0;
      Ready := False;
      Frames := 0;
      Last_Cmd := 0;
      Last_Seq := 0;
      Have_Rsp := False;
      CRC_Bad := False;
      Drop_Reply := False;
      Truncate := False;
      Bad_Ver := False;
      Partial := 0;
      Slots := [others => <>];
      M_Started := False;
      M_Len := 0;
      Have_Event := False;
      Event_Seq := 100;
   end Power_On;

   function Data_Ready return Boolean is (Ready);

   function Frames_Of return Natural is (Frames);
   function Last_Command return Unsigned_16 is (Last_Cmd);

   procedure Inject_CRC_Error (On : Boolean) is
   begin
      CRC_Bad := On;
   end Inject_CRC_Error;
   procedure Inject_Drop_Reply (On : Boolean) is
   begin
      Drop_Reply := On;
   end Inject_Drop_Reply;
   procedure Inject_Truncate (On : Boolean) is
   begin
      Truncate := On;
   end Inject_Truncate;
   procedure Inject_Partial (Bytes : Natural) is
   begin
      Partial := Bytes;
   end Inject_Partial;
   procedure Inject_Bad_Version (On : Boolean) is
   begin
      Bad_Ver := On;
   end Inject_Bad_Version;

   procedure Set_Address (A : IPv4_Address) is
   begin
      Addr := A;
   end Set_Address;

   procedure Peer_Accept (Slot : Byte) is
      P : Payload_Buffer;
      L : Payload_Length;
   begin
      if Slot in 1 .. 8 then
         Slots (Natural (Slot)).Connected := True;
         Put_Event_Status (P, L, Slot, 0);
         Prepare_Event (Sock_Connected, P, L);
      end if;
   end Peer_Accept;

   procedure Peer_Refuse (Slot : Byte) is
      P : Payload_Buffer;
      L : Payload_Length;
   begin
      if Slot in 1 .. 8 then
         Put_Event_Status (P, L, Slot, 1);
         Prepare_Event (Sock_Connected, P, L);
      end if;
   end Peer_Refuse;

   procedure Peer_Data (Slot : Byte; Data : Keel.Bus.SPI.Byte_Array) is
      P : Payload_Buffer;
      L : Payload_Length;
      B : Byte_Array (0 .. Data'Length - 1);
   begin
      for I in B'Range loop
         B (I) := Byte (Data (Data'First + I));
      end loop;
      Put_Sock_Send (P, L, Slot, B);
      Prepare_Event (Sock_Data, P, L);
   end Peer_Data;

   procedure Peer_Close (Slot : Byte) is
      P : Payload_Buffer;
      L : Payload_Length;
   begin
      Put_Event_Status (P, L, Slot, 0);
      Prepare_Event (Sock_Closed, P, L);
   end Peer_Close;

   procedure Peer_Datagram
     (Slot : Byte; From : IPv4_Address; Port : Unsigned_16;
      Data : Keel.Bus.SPI.Byte_Array)
   is
      P : Payload_Buffer;
      L : Payload_Length;
      B : Byte_Array (0 .. Data'Length - 1);
   begin
      for I in B'Range loop
         B (I) := Byte (Data (Data'First + I));
      end loop;
      Put_UDP (P, L, Slot, From, Port_Number (Port), B);
      Prepare_Event (Sock_Data, P, L);
   end Peer_Datagram;

   function Wire_Take (Slot : Byte) return Keel.Bus.SPI.Byte_Array is
      S : Slot_Rec renames Slots (Natural (Slot));
      R : Keel.Bus.SPI.Byte_Array (0 .. S.Wire_Len - 1);
   begin
      for I in R'Range loop
         R (I) := Keel.Bus.SPI.Byte (S.Wire (I));
      end loop;
      S.Wire_Len := 0;
      return R;
   end Wire_Take;

   function Matter_Started return Boolean is (M_Started);
   function Attr_Endpoint return Unsigned_16 is (M_EP);
   function Attr_Cluster return Unsigned_32 is (M_CL);
   function Attr_Id return Unsigned_32 is (M_AT);
   function Attr_Value return Keel.Bus.SPI.Byte_Array is
      R : Keel.Bus.SPI.Byte_Array (0 .. M_Len - 1);
   begin
      for I in R'Range loop
         R (I) := Keel.Bus.SPI.Byte (M_Val (I));
      end loop;
      return R;
   end Attr_Value;

   procedure Force_Reset is
      P : Payload_Buffer := [others => 0];
   begin
      Power_On;
      Prepare_Event (Booted, P, 0);
   end Force_Reset;
end Coprocessor_Model;
