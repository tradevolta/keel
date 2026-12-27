--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.Coprocessor_Commands
  with SPARK_Mode
is
   procedure Put_U16 (P : in out Payload_Buffer; At_Pos : Natural;
                      V : Unsigned_16)
     with Pre => At_Pos <= Max_Payload - 2
   is
   begin
      P (At_Pos)     := Byte (V and 16#FF#);
      P (At_Pos + 1) := Byte (Shift_Right (V, 8));
   end Put_U16;

   function U16_At (P : Payload_Buffer; At_Pos : Natural) return Unsigned_16 is
     ((Unsigned_16 (P (At_Pos))
       or Shift_Left (Unsigned_16 (P (At_Pos + 1)), 8)))
     with Pre => At_Pos <= Max_Payload - 2;

   procedure Put_U32 (P : in out Payload_Buffer; At_Pos : Natural;
                      V : Unsigned_32)
     with Pre => At_Pos <= Max_Payload - 4
   is
   begin
      P (At_Pos)     := Byte (V and 16#FF#);
      P (At_Pos + 1) := Byte (Shift_Right (V, 8) and 16#FF#);
      P (At_Pos + 2) := Byte (Shift_Right (V, 16) and 16#FF#);
      P (At_Pos + 3) := Byte (Shift_Right (V, 24));
   end Put_U32;

   function U32_At (P : Payload_Buffer; At_Pos : Natural) return Unsigned_32 is
     ((Unsigned_32 (P (At_Pos))
       or Shift_Left (Unsigned_32 (P (At_Pos + 1)), 8)
       or Shift_Left (Unsigned_32 (P (At_Pos + 2)), 16)
       or Shift_Left (Unsigned_32 (P (At_Pos + 3)), 24)))
     with Pre => At_Pos <= Max_Payload - 4;

   procedure Put_Addr (P : in out Payload_Buffer; At_Pos : Natural;
                       A : IPv4_Address)
     with Pre => At_Pos <= Max_Payload - 4
   is
   begin
      for I in 1 .. 4 loop
         P (At_Pos + I - 1) := A (I);
      end loop;
   end Put_Addr;

   function Addr_At (P : Payload_Buffer; At_Pos : Natural)
     return IPv4_Address is
     ([P (At_Pos), P (At_Pos + 1), P (At_Pos + 2), P (At_Pos + 3)])
     with Pre => At_Pos <= Max_Payload - 4;

   procedure Put_Hello
     (P : out Payload_Buffer; Length : out Payload_Length; Info : Hello_Info)
   is
   begin
      P := [others => 0];
      P (0) := Info.Version;
      Put_U16 (P, 1, Info.Max_Frame);
      Put_U32 (P, 3, Info.Capabilities);
      Length := 7;
   end Put_Hello;

   procedure Get_Hello
     (P : Payload_Buffer; Length : Payload_Length; Info : out Hello_Info;
      Ok : out Boolean)
   is
   begin
      Info := (others => <>);
      Ok := Length >= 7;
      if Ok then
         Info.Version := P (0);
         Info.Max_Frame := U16_At (P, 1);
         Info.Capabilities := U32_At (P, 3);
      end if;
   end Get_Hello;

   procedure Put_Net
     (P : out Payload_Buffer; Length : out Payload_Length; Info : Net_Info)
   is
   begin
      P := [others => 0];
      P (0) := Info.Link;
      Put_Addr (P, 1, Info.Address);
      Put_Addr (P, 5, Info.Netmask);
      Put_Addr (P, 9, Info.Gateway);
      Length := 13;
   end Put_Net;

   procedure Get_Net
     (P : Payload_Buffer; Length : Payload_Length; Info : out Net_Info;
      Ok : out Boolean)
   is
   begin
      Info := (others => <>);
      Ok := Length >= 13 and then P (0) <= 2;
      if Ok then
         Info.Link := P (0);
         Info.Address := Addr_At (P, 1);
         Info.Netmask := Addr_At (P, 5);
         Info.Gateway := Addr_At (P, 9);
      end if;
   end Get_Net;

   procedure Put_Sock_Open
     (P : out Payload_Buffer; Length : out Payload_Length;
      Slot : Byte; Kind : Byte; Local_Port : Port_Number)
   is
   begin
      P := [others => 0];
      P (0) := Slot;
      P (1) := Kind;
      Put_U16 (P, 2, Unsigned_16 (Local_Port));
      Length := 4;
   end Put_Sock_Open;

   procedure Get_Sock_Open
     (P : Payload_Buffer; Length : Payload_Length;
      Slot, Kind : out Byte; Local_Port : out Port_Number; Ok : out Boolean)
   is
   begin
      Slot := 0;
      Kind := 0;
      Local_Port := 0;
      Ok := Length >= 4 and then P (0) in 1 .. 8 and then P (1) in 0 .. 1;
      if Ok then
         Slot := P (0);
         Kind := P (1);
         Local_Port := Port_Number (U16_At (P, 2));
      end if;
   end Get_Sock_Open;

   procedure Put_Sock_Connect
     (P : out Payload_Buffer; Length : out Payload_Length;
      Slot : Byte; To : IPv4_Address; Port : Port_Number)
   is
   begin
      P := [others => 0];
      P (0) := Slot;
      Put_Addr (P, 1, To);
      Put_U16 (P, 5, Unsigned_16 (Port));
      Length := 7;
   end Put_Sock_Connect;

   procedure Get_Sock_Connect
     (P : Payload_Buffer; Length : Payload_Length;
      Slot : out Byte; To : out IPv4_Address; Port : out Port_Number;
      Ok : out Boolean)
   is
   begin
      Slot := 0;
      To := Any_Address;
      Port := 0;
      Ok := Length >= 7 and then P (0) in 1 .. 8;
      if Ok then
         Slot := P (0);
         To := Addr_At (P, 1);
         Port := Port_Number (U16_At (P, 5));
      end if;
   end Get_Sock_Connect;

   procedure Put_Sock_Listen
     (P : out Payload_Buffer; Length : out Payload_Length;
      Slot : Byte; Port : Port_Number)
   is
   begin
      P := [others => 0];
      P (0) := Slot;
      Put_U16 (P, 1, Unsigned_16 (Port));
      Length := 3;
   end Put_Sock_Listen;

   procedure Put_Slot
     (P : out Payload_Buffer; Length : out Payload_Length; Slot : Byte) is
   begin
      P := [others => 0];
      P (0) := Slot;
      Length := 1;
   end Put_Slot;

   procedure Get_Slot
     (P : Payload_Buffer; Length : Payload_Length; Slot : out Byte;
      Ok : out Boolean)
   is
   begin
      Slot := 0;
      Ok := Length >= 1 and then P (0) in 1 .. 8;
      if Ok then
         Slot := P (0);
      end if;
   end Get_Slot;

   procedure Put_Sock_Send
     (P : out Payload_Buffer; Length : out Payload_Length;
      Slot : Byte; Data : Byte_Array)
   is
   begin
      P := [others => 0];
      P (0) := Slot;
      for I in 0 .. Data'Length - 1 loop
         P (1 + I) := Data (Data'First + I);
      end loop;
      Length := 1 + Data'Length;
   end Put_Sock_Send;

   procedure Get_Sock_Send
     (P : Payload_Buffer; Length : Payload_Length;
      Slot : out Byte; First, Last : out Natural; Ok : out Boolean)
   is
   begin
      Slot := 0;
      First := 0;
      Last := 0;
      Ok := Length >= 1 and then P (0) in 1 .. 8;
      if Ok then
         Slot := P (0);
         First := 1;
         Last := Length - 1;
      end if;
   end Get_Sock_Send;

   procedure Put_UDP
     (P : out Payload_Buffer; Length : out Payload_Length;
      Slot : Byte; To : IPv4_Address; Port : Port_Number; Data : Byte_Array)
   is
   begin
      P := [others => 0];
      P (0) := Slot;
      Put_Addr (P, 1, To);
      Put_U16 (P, 5, Unsigned_16 (Port));
      for I in 0 .. Data'Length - 1 loop
         P (7 + I) := Data (Data'First + I);
      end loop;
      Length := 7 + Data'Length;
   end Put_UDP;

   procedure Get_UDP
     (P : Payload_Buffer; Length : Payload_Length;
      Slot : out Byte; To : out IPv4_Address; Port : out Port_Number;
      First, Last : out Natural; Ok : out Boolean)
   is
   begin
      Slot := 0;
      To := Any_Address;
      Port := 0;
      First := 0;
      Last := 0;
      Ok := Length >= 7 and then P (0) in 1 .. 8;
      if Ok then
         Slot := P (0);
         To := Addr_At (P, 1);
         Port := Port_Number (U16_At (P, 5));
         First := 7;
         Last := Length - 1;
      end if;
   end Get_UDP;

   procedure Put_Event_Status
     (P : out Payload_Buffer; Length : out Payload_Length;
      Slot, Reason : Byte)
   is
   begin
      P := [others => 0];
      P (0) := Slot;
      P (1) := Reason;
      Length := 2;
   end Put_Event_Status;

   procedure Get_Event_Status
     (P : Payload_Buffer; Length : Payload_Length;
      Slot, Reason : out Byte; Ok : out Boolean)
   is
   begin
      Slot := 0;
      Reason := 0;
      Ok := Length >= 2 and then P (0) in 1 .. 8;
      if Ok then
         Slot := P (0);
         Reason := P (1);
      end if;
   end Get_Event_Status;

   procedure Put_Matter_Attr
     (P : out Payload_Buffer; Length : out Payload_Length;
      Endpoint : Unsigned_16; Cluster, Attribute : Unsigned_32;
      Value : Byte_Array)
   is
   begin
      P := [others => 0];
      Put_U16 (P, 0, Endpoint);
      Put_U32 (P, 2, Cluster);
      Put_U32 (P, 6, Attribute);
      P (10) := Byte (Value'Length);
      for I in 0 .. Value'Length - 1 loop
         P (11 + I) := Value (Value'First + I);
      end loop;
      Length := 11 + Value'Length;
   end Put_Matter_Attr;

   procedure Get_Matter_Attr
     (P : Payload_Buffer; Length : Payload_Length;
      Endpoint : out Unsigned_16; Cluster, Attribute : out Unsigned_32;
      First, Last : out Natural; Ok : out Boolean)
   is
      N : Natural;
   begin
      Endpoint := 0;
      Cluster := 0;
      Attribute := 0;
      First := 0;
      Last := 0;
      Ok := False;
      if Length < 11 then
         return;
      end if;
      N := Natural (P (10));
      if N > Max_Attr or else 11 + N > Length then
         return;
      end if;
      Endpoint := U16_At (P, 0);
      Cluster := U32_At (P, 2);
      Attribute := U32_At (P, 6);
      First := 11;
      Last := 10 + N;
      Ok := True;
   end Get_Matter_Attr;

   procedure Put_WiFi
     (P : out Payload_Buffer; Length : out Payload_Length;
      SSID, Key : Byte_Array)
   is
      N : Natural := 0;
   begin
      P := [others => 0];
      P (0) := Byte (SSID'Length);
      for I in 0 .. SSID'Length - 1 loop
         P (1 + I) := SSID (SSID'First + I);
      end loop;
      N := 1 + SSID'Length;
      P (N) := Byte (Key'Length);
      for I in 0 .. Key'Length - 1 loop
         P (N + 1 + I) := Key (Key'First + I);
      end loop;
      Length := N + 1 + Key'Length;
   end Put_WiFi;
end Keel.Net.Coprocessor_Commands;
