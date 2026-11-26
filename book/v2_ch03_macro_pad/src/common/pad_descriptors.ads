--  SPDX-License-Identifier: Apache-2.0
--  What the macro pad tells the host: one device of two functions.
--  A CDC-ACM serial port, interfaces 0 and 1, tied together by an
--  interface association; and a HID boot keyboard, interface 2.
with Keel.USB;                 use Keel.USB;
with Keel.USB.Descriptors;     use Keel.USB.Descriptors;
with Keel.USB.Device.CDC_ACM;  use Keel.USB.Device.CDC_ACM;
with Keel.USB.Device.HID;      use Keel.USB.Device.HID;

package Pad_Descriptors is
   --  1209h/0001h is pid.codes' test PID, for private testing only.
   --  It is not unique: never ship a device with it.
   Device : constant Device_Descriptor :=
     (USB_Version    => 16#0200#,
      --  Miscellaneous, common class, interface association: a
      --  composite device whose functions say what they are
      Class          => 16#EF#,
      Subclass       => 16#02#,
      Protocol       => 16#01#,
      Max_Packet_0   => 64,
      Vendor         => 16#1209#,
      Product        => 16#0001#,
      Release        => 16#0050#,
      Manufacturer   => 1,
      Product_Name   => 2,
      Serial_Number  => 3,
      Configurations => 1);

   Strings : constant String :=
     "Keel|Keel macro pad|V2CH03-0001|keelsh console|macro keys";

   --  The endpoints: the console's data on 1 OUT and 1 IN, its
   --  notifications on 3 IN, the keyboard's reports on 2 IN
   Console_Out : constant Endpoint := (1, Data_Out);
   Console_In  : constant Endpoint := (1, Data_In);
   Keys_In     : constant Endpoint := (2, Data_In);
   Notify_In   : constant Endpoint := (3, Data_In);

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
      (CDC_Call_Management, Call_Capabilities => 0,
       Data_Interface => 1),
      (CDC_Abstract_Control, ACM_Capabilities => Line_Requests),
      (CDC_Union, Control_Interface => 0, Subordinate => 1),
      (Endpoint_Item, Address => Notify_In, Transfer => Interrupt,
       Size => 8, Interval => 16),
      (Interface_Item, Number => 1, Endpoints => 2,
       Class => Data_Class, others => <>),
      (Endpoint_Item, Address => Console_Out, Transfer => Bulk,
       Size => 64, Interval => 0),
      (Endpoint_Item, Address => Console_In, Transfer => Bulk,
       Size => 64, Interval => 0),
      (Interface_Item, Number => 2, Endpoints => 1,
       Class => HID_Class, Subclass => Boot_Subclass,
       Protocol => Keyboard_Protocol, Name => 5, others => <>),
      (HID_Descriptor, HID_Version => 16#0111#, Country => 0,
       Report_Length => Keyboard_Report'Length),
      (Endpoint_Item, Address => Keys_In, Transfer => Interrupt,
       Size => 8, Interval => 10)];
end Pad_Descriptors;
