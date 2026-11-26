--  SPDX-License-Identifier: Apache-2.0
--  The macro pad's USB device: the stack, a CDC-ACM serial port for
--  keelsh and a boot keyboard for the macro keys, on one controller.
with Keel;                            use Keel;
with Keel.USB;                        use Keel.USB;
with Keel.USB.Device;                 use Keel.USB.Device;
with Keel.USB.Device.CDC_ACM.Serial;
with Keel.USB.Device.HID.Keyboard;
with Keel.USB.Device.Stack;
with Pad_Descriptors;                 use Pad_Descriptors;
with USB_Port;

package Pad_USB is
   --  The controller, then the device on the bus
   procedure Start (Stat : out Status);

   --  Everything USB has to do now. The main loop calls it as often
   --  as it can, and the console calls it while it waits.
   procedure Poll;

   package Console is new Keel.USB.Device.CDC_ACM.Serial
     (USB_Port.Signature, Data_Out => Console_Out.Number,
      Data_In => Console_In.Number, Wait => Poll);

   package Keys is new Keel.USB.Device.HID.Keyboard
     (USB_Port.Signature, Report_In => Keys_In.Number);

   --  Requests go to the function that owns their interface
   procedure Class_Setup
     (C      : in out USB_Port.Controller;
      S      : Setup_Packet;
      Act    : out Class_Action;
      Reply  : out Reply_Bytes;
      Length : out Natural);
   procedure Class_Data
     (C : in out USB_Port.Controller; S : Setup_Packet;
      Data : Byte_Array);
   procedure Configured (C : in out USB_Port.Controller; Value : Byte);
   procedure Endpoint_Event (C : in out USB_Port.Controller; E : Event);

   package Device_Stack is new Keel.USB.Device.Stack
     (USB_Port.Signature, Pad_Descriptors.Device, Config, Strings,
      Class_Setup, Class_Data, Configured, Endpoint_Event);
end Pad_USB;
