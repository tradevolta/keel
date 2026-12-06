--  SPDX-License-Identifier: Apache-2.0
--  A USB HID boot keyboard on the Pico 2 W's micro-USB socket, for
--  USB_Keyboard. Every computer has a driver for it already.
with Keel;                           use Keel;
with Keel.USB;                       use Keel.USB;
with Keel.USB.Descriptors;           use Keel.USB.Descriptors;
with Keel.USB.Device;                use Keel.USB.Device;
with Keel.USB.Device.HID;            use Keel.USB.Device.HID;
with Keel.USB.Device.HID.Keyboard;
with Keel.USB.Device.Stack;
with Keel.USB.RP2350;

package Keys_USB is
   package UDC renames Keel.USB.RP2350;
   package Port is new Controller_Signature
     (UDC.Controller, UDC.Poll, UDC.Open, UDC.Send, UDC.Arm, UDC.Take,
      UDC.Stall, UDC.Set_Address, UDC.Connect);

   Chip : UDC.Controller;

   --  pid.codes' test VID/PID: fine on your desk, not for a product
   Device : constant Device_Descriptor :=
     (USB_Version    => 16#0200#,
      Class          => 0,   --  each interface says what it is
      Subclass       => 0,
      Protocol       => 0,
      Max_Packet_0   => 64,
      Vendor         => 16#1209#,
      Product        => 16#0002#,
      Release        => 16#0100#,
      Manufacturer   => 1,
      Product_Name   => 2,
      Serial_Number  => 3,
      Configurations => 1);

   Strings : constant String := "Keel|Keel keyboard|DOCS-0002|keys";

   Keys_EP : constant Endpoint := (1, Data_In);

   Config : constant Item_List :=
     [(Configuration, Value => 1, Max_Power => 100, others => <>),
      (Interface_Item, Number => 0, Endpoints => 1,
       Class => HID_Class, Subclass => Boot_Subclass,
       Protocol => Keyboard_Protocol, Name => 4, others => <>),
      (HID_Descriptor, HID_Version => 16#0111#, Country => 0,
       Report_Length => Keyboard_Report'Length),
      (Endpoint_Item, Address => Keys_EP, Transfer => Interrupt,
       Size => 8, Interval => 10)];

   --  Call often: it runs the stack and sends queued key reports
   procedure Poll;

   package Keys is new Keel.USB.Device.HID.Keyboard
     (Port, Report_In => Keys_EP.Number);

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
end Keys_USB;
