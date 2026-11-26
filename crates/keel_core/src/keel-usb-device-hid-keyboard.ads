--  SPDX-License-Identifier: Apache-2.0
--  Keel.USB.Device.HID.Keyboard: the keyboard. Press and Type_Text
--  queue reports; Poll sends one each time the host takes the last,
--  which it does once per bInterval. Every key goes down in one
--  report and up in the next, so the same key twice types twice.
generic
   with package Port is new Keel.USB.Controller_Signature (<>);
   --  The interrupt IN endpoint
   Report_In : Endpoint_Number;
   --  2**Queue_Bits reports can wait
   Queue_Bits : Positive := 7;
package Keel.USB.Device.HID.Keyboard is
   --  The class procedures, for the stack
   procedure Setup
     (C      : in out Port.Controller;
      S      : Setup_Packet;
      Act    : out Class_Action;
      Reply  : out Reply_Bytes;
      Length : out Natural);
   procedure Data
     (C : in out Port.Controller; S : Setup_Packet; D : Byte_Array);
   procedure Configured (C : in out Port.Controller; On : Boolean);
   procedure Endpoint_Event (C : in out Port.Controller; E : Event);
   procedure Poll (C : in out Port.Controller);

   --  Key down with Mods held, then every key up. Queued is False
   --  when the queue has no room for both reports.
   procedure Press
     (Mods : Modifiers; Key : Usage; Queued : out Boolean);

   --  Each character that has a key, pressed and let go; Count of
   --  Text's characters were queued, and characters no key types
   --  are skipped
   procedure Type_Text (Text : String; Count : out Natural);

   --  Reports waiting
   function Waiting return Natural;
   function Is_Ready return Boolean;
   --  What the host last set: the LEDs, the idle rate in 4 ms
   --  units, and the protocol, 0 boot or 1 report
   function Lights return LEDs;
   function Idle_Rate return Byte;
   function Protocol return Byte;
   function Reports_Sent return Natural;
end Keel.USB.Device.HID.Keyboard;
