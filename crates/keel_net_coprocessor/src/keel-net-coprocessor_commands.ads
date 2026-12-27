--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.Coprocessor_Commands (experimental): the command set of
--  docs/design/iot-networking.md section 8.4, with fixed binary
--  payloads (decision 5). The ESP32 firmware lives in a separate
--  repository (decision 10); this package is the Ada side's layout
--  of every command and event, in SPARK and proved.
with Interfaces; use Interfaces;
with Keel.Net.Coprocessor_Frames; use Keel.Net.Coprocessor_Frames;

package Keel.Net.Coprocessor_Commands
  with Pure, SPARK_Mode
is
   --  Link
   Hello : constant Unsigned_16 := 16#0001#;
   Ping  : constant Unsigned_16 := 16#0002#;
   Reset : constant Unsigned_16 := 16#0003#;
   Booted : constant Unsigned_16 := 16#0101#;
   Fault  : constant Unsigned_16 := 16#0102#;

   --  Network
   Cmd_Net_Status : constant Unsigned_16 := 16#0201#;
   Provision_WiFi : constant Unsigned_16 := 16#0202#;
   Net_Up         : constant Unsigned_16 := 16#0301#;
   Net_Down       : constant Unsigned_16 := 16#0302#;

   --  Sockets
   Sock_Open    : constant Unsigned_16 := 16#0401#;
   Sock_Connect : constant Unsigned_16 := 16#0402#;
   Sock_Listen  : constant Unsigned_16 := 16#0403#;
   Sock_Send    : constant Unsigned_16 := 16#0404#;
   Sock_Close   : constant Unsigned_16 := 16#0405#;
   UDP_Send_To  : constant Unsigned_16 := 16#0406#;
   Sock_Recv    : constant Unsigned_16 := 16#0407#;
   UDP_Recv     : constant Unsigned_16 := 16#0408#;
   Sock_Connected : constant Unsigned_16 := 16#0501#;
   Sock_Data      : constant Unsigned_16 := 16#0502#;
   Sock_Closed    : constant Unsigned_16 := 16#0503#;

   --  Matter
   Matter_Start              : constant Unsigned_16 := 16#0601#;
   Matter_Set_Attribute      : constant Unsigned_16 := 16#0602#;
   Matter_Get_Attribute      : constant Unsigned_16 := 16#0603#;
   Matter_Open_Commissioning : constant Unsigned_16 := 16#0604#;
   Matter_Factory_Reset      : constant Unsigned_16 := 16#0605#;
   Matter_Attribute_Written  : constant Unsigned_16 := 16#0701#;
   Matter_Commissioned       : constant Unsigned_16 := 16#0702#;
   Matter_Command            : constant Unsigned_16 := 16#0703#;

   Cap_Sockets : constant Unsigned_32 := 1;
   Cap_Matter  : constant Unsigned_32 := 2;
   Cap_WiFi    : constant Unsigned_32 := 4;

   Max_SSID : constant := 32;
   Max_Key  : constant := 64;
   Max_Attr : constant := 64;
   --  Sock_Send / Sock_Data: slot (1) then data
   Max_Sock_Data : constant := Max_Payload - 1;
   --  UDP_Send_To / UDP_Recv: slot, address, port, then data
   Max_UDP_Data  : constant := Max_Payload - 7;

   type Hello_Info is record
      Version      : Byte := Protocol_Version;
      Max_Frame    : Unsigned_16 :=
        Unsigned_16 (Coprocessor_Frames.Max_Frame);
      Capabilities : Unsigned_32 := Cap_Sockets or Cap_Matter or Cap_WiFi;
   end record;

   type Net_Info is record
      Link    : Byte := 0;  --  0 down, 1 up, 2 address ready
      Address : IPv4_Address := Any_Address;
      Netmask : IPv4_Address := Any_Address;
      Gateway : IPv4_Address := Any_Address;
   end record;

   procedure Put_Hello
     (P : out Payload_Buffer; Length : out Payload_Length; Info : Hello_Info)
     with Post => Length = 7;
   procedure Get_Hello
     (P : Payload_Buffer; Length : Payload_Length; Info : out Hello_Info;
      Ok : out Boolean)
     with Post => (if Ok then Length >= 7);

   procedure Put_Net
     (P : out Payload_Buffer; Length : out Payload_Length; Info : Net_Info)
     with Post => Length = 13;
   procedure Get_Net
     (P : Payload_Buffer; Length : Payload_Length; Info : out Net_Info;
      Ok : out Boolean)
     with Post => (if Ok then Length >= 13);

   procedure Put_Sock_Open
     (P : out Payload_Buffer; Length : out Payload_Length;
      Slot : Byte; Kind : Byte; Local_Port : Port_Number)
     with Pre  => Slot in 1 .. 8 and then Kind in 0 .. 1,
          Post => Length = 4;
   procedure Get_Sock_Open
     (P : Payload_Buffer; Length : Payload_Length;
      Slot, Kind : out Byte; Local_Port : out Port_Number; Ok : out Boolean)
     with Post => (if Ok then Length >= 4
                     and then Slot in 1 .. 8
                     and then Kind in 0 .. 1);

   procedure Put_Sock_Connect
     (P : out Payload_Buffer; Length : out Payload_Length;
      Slot : Byte; To : IPv4_Address; Port : Port_Number)
     with Pre => Slot in 1 .. 8, Post => Length = 7;
   procedure Get_Sock_Connect
     (P : Payload_Buffer; Length : Payload_Length;
      Slot : out Byte; To : out IPv4_Address; Port : out Port_Number;
      Ok : out Boolean)
     with Post => (if Ok then Length >= 7 and then Slot in 1 .. 8);

   procedure Put_Sock_Listen
     (P : out Payload_Buffer; Length : out Payload_Length;
      Slot : Byte; Port : Port_Number)
     with Pre => Slot in 1 .. 8, Post => Length = 3;

   procedure Put_Slot
     (P : out Payload_Buffer; Length : out Payload_Length; Slot : Byte)
     with Pre => Slot in 1 .. 8, Post => Length = 1;
   procedure Get_Slot
     (P : Payload_Buffer; Length : Payload_Length; Slot : out Byte;
      Ok : out Boolean)
     with Post => (if Ok then Length >= 1 and then Slot in 1 .. 8);

   procedure Put_Sock_Send
     (P : out Payload_Buffer; Length : out Payload_Length;
      Slot : Byte; Data : Byte_Array)
     with Pre  => Slot in 1 .. 8 and then Data'Length <= Max_Sock_Data,
          Post => Length = 1 + Data'Length;
   procedure Get_Sock_Send
     (P : Payload_Buffer; Length : Payload_Length;
      Slot : out Byte; First, Last : out Natural; Ok : out Boolean)
     with Post => (if Ok then Length >= 1 and then Slot in 1 .. 8
                     and then First = 1
                     and then Last = Length - 1);

   procedure Put_UDP
     (P : out Payload_Buffer; Length : out Payload_Length;
      Slot : Byte; To : IPv4_Address; Port : Port_Number; Data : Byte_Array)
     with Pre  => Slot in 1 .. 8 and then Data'Length <= Max_UDP_Data,
          Post => Length = 7 + Data'Length;
   procedure Get_UDP
     (P : Payload_Buffer; Length : Payload_Length;
      Slot : out Byte; To : out IPv4_Address; Port : out Port_Number;
      First, Last : out Natural; Ok : out Boolean)
     with Post => (if Ok then Length >= 7 and then Slot in 1 .. 8
                     and then First = 7
                     and then Last = Length - 1);

   procedure Put_Event_Status
     (P : out Payload_Buffer; Length : out Payload_Length;
      Slot, Reason : Byte)
     with Pre => Slot in 1 .. 8, Post => Length = 2;
   procedure Get_Event_Status
     (P : Payload_Buffer; Length : Payload_Length;
      Slot, Reason : out Byte; Ok : out Boolean)
     with Post => (if Ok then Length >= 2 and then Slot in 1 .. 8);

   procedure Put_Matter_Attr
     (P : out Payload_Buffer; Length : out Payload_Length;
      Endpoint : Unsigned_16; Cluster, Attribute : Unsigned_32;
      Value : Byte_Array)
     with Pre  => Value'Length <= Max_Attr
                  and then 11 + Value'Length <= Max_Payload,
          Post => Length = 11 + Value'Length;
   procedure Get_Matter_Attr
     (P : Payload_Buffer; Length : Payload_Length;
      Endpoint : out Unsigned_16; Cluster, Attribute : out Unsigned_32;
      First, Last : out Natural; Ok : out Boolean)
     with Post => (if Ok then Length >= 11
                     and then First = 11
                     and then Last >= First - 1
                     and then Last < Length
                     and then Last - First + 1 <= Max_Attr);

   procedure Put_WiFi
     (P : out Payload_Buffer; Length : out Payload_Length;
      SSID, Key : Byte_Array)
     with Pre  => SSID'Length in 1 .. Max_SSID
                  and then (Key'Length = 0
                            or else Key'Length in 8 .. Max_Key)
                  and then 2 + SSID'Length + Key'Length <= Max_Payload,
          Post => Length = 2 + SSID'Length + Key'Length;
end Keel.Net.Coprocessor_Commands;
