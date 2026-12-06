--  SPDX-License-Identifier: Apache-2.0
--  A USB CDC ACM serial port ("virtual COM port") on the Pico 2 W's
--  micro-USB socket, for USB_Serial. The host sees /dev/ttyACM0 on
--  Linux, a COM port on Windows. The descriptors say what the device
--  is; the stack answers the host's standard requests and hands the
--  class requests to Console.
with Keel;                           use Keel;
with Keel.USB;                       use Keel.USB;
with Keel.USB.Descriptors;           use Keel.USB.Descriptors;
with Keel.USB.Device;                use Keel.USB.Device;
with Keel.USB.Device.CDC_ACM;        use Keel.USB.Device.CDC_ACM;
with Keel.USB.Device.CDC_ACM.Serial;
with Keel.USB.Device.Stack;
with Keel.USB.RP2350;

package Serial_USB is
   package UDC renames Keel.USB.RP2350;
   package Port is new Controller_Signature
     (UDC.Controller, UDC.Poll, UDC.Open, UDC.Send, UDC.Arm, UDC.Take,
      UDC.Stall, UDC.Set_Address, UDC.Connect);

   Chip : UDC.Controller;

   --  pid.codes' test VID/PID: fine on your desk, not for a product
   Device : constant Device_Descriptor :=
     (USB_Version    => 16#0200#,
      Class          => 16#EF#,   --  composite, with an association
      Subclass       => 16#02#,
      Protocol       => 16#01#,
      Max_Packet_0   => 64,
      Vendor         => 16#1209#,
      Product        => 16#0001#,
      Release        => 16#0100#,
      Manufacturer   => 1,
      Product_Name   => 2,
      Serial_Number  => 3,
      Configurations => 1);

   --  String descriptors 1, 2, 3, 4, separated by '|'
   Strings : constant String := "Keel|Keel serial|DOCS-0001|console";

   Data_Out_EP : constant Endpoint := (1, Data_Out);
   Data_In_EP  : constant Endpoint := (1, Data_In);
   Notify_EP   : constant Endpoint := (2, Data_In);

   Config : constant Item_List :=
     [(Configuration, Value => 1, Max_Power => 100, others => <>),
      (Association, First_Interface => 0, Interface_Count => 2,
       Function_Class => Communications_Class,
       Function_Sub => ACM_Subclass, Function_Proto => 0,
       Function_Name => 4),
      (Interface_Item, Number => 0, Endpoints => 1,
       Class => Communications_Class, Subclass => ACM_Subclass,
       Name => 4, others => <>),
      (CDC_Header, CDC_Version => 16#0120#),
      (CDC_Call_Management, Call_Capabilities => 0, Data_Interface => 1),
      (CDC_Abstract_Control, ACM_Capabilities => Line_Requests),
      (CDC_Union, Control_Interface => 0, Subordinate => 1),
      (Endpoint_Item, Address => Notify_EP, Transfer => Interrupt,
       Size => 8, Interval => 16),
      (Interface_Item, Number => 1, Endpoints => 2,
       Class => Data_Class, others => <>),
      (Endpoint_Item, Address => Data_Out_EP, Transfer => Bulk,
       Size => 64, Interval => 0),
      (Endpoint_Item, Address => Data_In_EP, Transfer => Bulk,
       Size => 64, Interval => 0)];

   --  Call often: it runs the stack and moves the console's data
   procedure Poll;

   package Console is new Keel.USB.Device.CDC_ACM.Serial
     (Port, Data_Out => Data_Out_EP.Number, Data_In => Data_In_EP.Number,
      Wait => Poll);

   procedure Class_Setup
     (C      : in out UDC.Controller;
      S      : Setup_Packet;
      Act    : out Class_Action;
      Reply  : out Reply_Bytes;
      Length : out Natural);
   procedure Class_Data
     (C : in out UDC.Controller; S : Setup_Packet; Data : Byte_Array);
   procedure Configured (C : in out UDC.Controller; Value : Byte);
   procedure Endpoint_Event (C : in out UDC.Controller; E : Event);

   package Device_Stack is new Keel.USB.Device.Stack
     (Port, Device, Config, Strings,
      Class_Setup, Class_Data, Configured, Endpoint_Event);

   --  Open the controller and connect to the host
   procedure Start (Stat : out Status);
end Serial_USB;
