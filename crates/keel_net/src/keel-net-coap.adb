--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.CoAP
  with SPARK_Mode
is

   function Type_Bits (T : Msg_Type) return Byte is
     (case T is
         when Confirmable     => 0,
         when Non_Confirmable => 1,
         when Acknowledgement => 2,
         when Reset           => 3);

   function Type_Of (B : Byte) return Msg_Type is
     (case B is
         when 0 => Confirmable,
         when 1 => Non_Confirmable,
         when 2 => Acknowledgement,
         when others => Reset);

   procedure Parse_Header
     (Data : Byte_Array; T : out Msg_Type; TKL : out Natural;
      Code : out Natural; Msg_Id : out Unsigned_16; Stat : out Parse_Status)
   is
   begin
      T := Confirmable;
      TKL := 0;
      Code := 0;
      Msg_Id := 0;
      if Data'Length < 4 then
         Stat := Incomplete;
         return;
      end if;
      if Shift_Right (Data (Data'First), 6) /= Version then
         Stat := Malformed;
         return;
      end if;
      T := Type_Of (Shift_Right (Data (Data'First), 4) and 3);
      TKL := Natural (Data (Data'First) and 16#0F#);
      if TKL > Max_Token then
         TKL := Max_Token;
         Stat := Malformed;
         return;
      end if;
      Code := Natural (Data (Data'First + 1));
      Msg_Id := Shift_Left (Unsigned_16 (Data (Data'First + 2)), 8)
        or Unsigned_16 (Data (Data'First + 3));
      if Data'Length < 4 + TKL then
         Stat := Incomplete;
         return;
      end if;
      Stat := Ok;
   end Parse_Header;

   procedure Start
     (C : in out Client; Now : Keel.Time.Time; Stat : out Net_Status)
   is
      pragma Unreferenced (Now);
   begin
      C.State := Idle;
      C.Tx_Len := 0;
      C.Rx_Len := 0;
      C.Tries := 0;
      C.Pay_First := 1;
      C.Pay_Last := 0;
      C.Opened := True;
      Stat := Ok;
   end Start;

   procedure Request
     (C : in out Client; Code_Class : Class_Code; Code_Detail : Detail_Code;
      Msg_Id : Unsigned_16; Token : Byte_Array; Path : String;
      Payload : Byte_Array; Now : Keel.Time.Time; Stat : out Net_Status)
   is
      TKL : constant Natural := Token'Length;
      Pos : Natural := 0;
      Need : Natural;
   begin
      if not C.Opened then
         Stat := Not_Open;
         return;
      end if;
      --  header 4 + token + Uri-Path option (1 + path) + payload marker
      Need := 4 + TKL + (if Path'Length > 0 then 1 + Path'Length else 0)
        + (if Payload'Length > 0 then 1 + Payload'Length else 0);
      if Need > C.Tx_Size or else Path'Length > 12 then
         Stat := No_Resources;
         return;
      end if;
      C.Tx := [others => 0];
      C.Tx (1) := Shift_Left (Byte (Version), 6)
        or Shift_Left (Type_Bits (Confirmable), 4)
        or Byte (TKL);
      C.Tx (2) := Byte (Natural (Code_Class) * 32 + Natural (Code_Detail));
      C.Tx (3) := Byte (Shift_Right (Msg_Id, 8));
      C.Tx (4) := Byte (Msg_Id and 16#FF#);
      Pos := 5;
      for K in 1 .. Token'Length loop
         pragma Loop_Invariant (4 + K <= C.Tx_Size);
         C.Tx (4 + K) := Token (Token'First + K - 1);
      end loop;
      Pos := 5 + Token'Length;
      if Path'Length > 0 then
         --  option delta 11 (Uri-Path), length = Path'Length
         C.Tx (Pos) := Byte (11 * 16 + Path'Length);
         for K in 1 .. Path'Length loop
            pragma Loop_Invariant (Pos + K <= C.Tx_Size);
            C.Tx (Pos + K) := Character'Pos (Path (Path'First + K - 1));
         end loop;
         Pos := Pos + 1 + Path'Length;
      end if;
      if Payload'Length > 0 then
         C.Tx (Pos) := 16#FF#;
         for K in 1 .. Payload'Length loop
            pragma Loop_Invariant (Pos + K <= C.Tx_Size);
            C.Tx (Pos + K) := Payload (Payload'First + K - 1);
         end loop;
         Pos := Pos + 1 + Payload'Length;
      end if;
      C.Tx_Len := Pos - 1;
      C.Msg_Id := Msg_Id;
      C.Tries := 0;
      C.State := Awaiting;
      C.Deadline := Now + ACK_Timeout;
      Stat := Ok;
   end Request;

   function Tx_Data (C : Client) return Byte_Array is
     (C.Tx (1 .. C.Tx_Len));

   procedure On_Datagram
     (C : in out Client; Data : Byte_Array; Now : Keel.Time.Time;
      Stat : out Net_Status)
   is
      pragma Unreferenced (Now);
      T : Msg_Type;
      TKL : Natural;
      Code : Natural;
      Id : Unsigned_16;
      PS : Parse_Status;
      I : Natural;
   begin
      Parse_Header (Data, T, TKL, Code, Id, PS);
      if PS /= Ok then
         Stat := Protocol_Error;
         C.State := Failed;
         return;
      end if;
      if Id /= C.Msg_Id then
         Stat := Would_Block;
         return;
      end if;
      if Data'Length > C.Rx_Size then
         Stat := No_Resources;
         C.State := Failed;
         return;
      end if;
      C.Rx_Len := Data'Length;
      for K in 1 .. Data'Length loop
         C.Rx (K) := Data (Data'First + K - 1);
      end loop;
      C.Code := Code;
      --  Skip token and options to the payload marker
      I := 5 + TKL;
      while I <= Data'Length loop
         pragma Loop_Invariant (Valid (C));
         pragma Loop_Invariant (C.Rx_Len = Data'Length);
         pragma Loop_Invariant (I in 1 .. Data'Length + 1);
         pragma Loop_Invariant (Data'Length <= C.Rx_Size);
         pragma Loop_Variant (Increases => I);
         exit when C.Rx (I) = 16#FF#;
         declare
            Opt : constant Byte := C.Rx (I);
            Opt_Delta : constant Natural := Natural (Shift_Right (Opt, 4));
            Len : constant Natural := Natural (Opt and 16#0F#);
         begin
            if Opt_Delta = 15 or else Len = 15 then
               Stat := Protocol_Error;
               C.State := Failed;
               return;
            end if;
            I := I + 1 + Len;
            if I > Data'Length + 1 then
               Stat := Protocol_Error;
               C.State := Failed;
               return;
            end if;
         end;
      end loop;
      if I <= Data'Length and then I <= C.Rx_Size
        and then C.Rx (I) = 16#FF#
      then
         C.Pay_First := I + 1;
         C.Pay_Last := Data'Length;
      else
         C.Pay_First := 1;
         C.Pay_Last := 0;
      end if;
      C.State := Complete;
      Stat := Ok;
   end On_Datagram;

   procedure Tick
     (C : in out Client; Now : Keel.Time.Time; Retransmit : out Boolean) is
   begin
      Retransmit := False;
      if C.State /= Awaiting then
         return;
      end if;
      if Now < C.Deadline then
         return;
      end if;
      if C.Tries >= Max_Retransmit then
         C.State := Failed;
         return;
      end if;
      C.Tries := C.Tries + 1;
      Retransmit := True;
      C.Deadline := Now + ACK_Timeout;
   end Tick;

   function Payload_Of (C : Client) return Byte_Array is
   begin
      if C.Pay_Last < C.Pay_First or else C.State /= Complete then
         return C.Rx (1 .. 0);
      end if;
      if C.Pay_First > C.Rx_Size or else C.Pay_Last > C.Rx_Size then
         return C.Rx (1 .. 0);
      end if;
      return C.Rx (C.Pay_First .. C.Pay_Last);
   end Payload_Of;
end Keel.Net.CoAP;
