--  SPDX-License-Identifier: Apache-2.0
--  Keel.USB.Device.HID: a keyboard, as the Human Interface Device
--  class describes one (HID 1.11), in the boot protocol a PC's
--  firmware also understands. Codes, the report descriptor, the
--  eight-byte report, and the keys of the HID Usage Tables'
--  keyboard page. The class itself is Keel.USB.Device.HID.Keyboard.
package Keel.USB.Device.HID
  with Pure, SPARK_Mode
is
   --  Class codes (HID 1.11, 4.1 to 4.3)
   HID_Class         : constant Byte := 16#03#;
   Boot_Subclass     : constant Byte := 16#01#;
   Keyboard_Protocol : constant Byte := 16#01#;

   --  Descriptor types (7.1) and class requests (7.2)
   HID_Type     : constant Byte := 16#21#;
   Report_Type  : constant Byte := 16#22#;
   Get_Report   : constant Byte := 16#01#;
   Get_Idle     : constant Byte := 16#02#;
   Get_Protocol : constant Byte := 16#03#;
   Set_Report   : constant Byte := 16#09#;
   Set_Idle     : constant Byte := 16#0A#;
   Set_Protocol : constant Byte := 16#0B#;

   --  The boot keyboard's report descriptor, item by item as HID
   --  1.11, Appendix E.6 gives it. Input: a byte of modifiers, a
   --  reserved byte and six key codes. Output: five LEDs.
   Keyboard_Report : constant Byte_Array :=
     [16#05#, 16#01#, 16#09#, 16#06#, 16#A1#, 16#01#,
      16#05#, 16#07#, 16#19#, 16#E0#, 16#29#, 16#E7#,
      16#15#, 16#00#, 16#25#, 16#01#, 16#75#, 16#01#,
      16#95#, 16#08#, 16#81#, 16#02#, 16#95#, 16#01#,
      16#75#, 16#08#, 16#81#, 16#01#, 16#95#, 16#05#,
      16#75#, 16#01#, 16#05#, 16#08#, 16#19#, 16#01#,
      16#29#, 16#05#, 16#91#, 16#02#, 16#95#, 16#01#,
      16#75#, 16#03#, 16#91#, 16#01#, 16#95#, 16#06#,
      16#75#, 16#08#, 16#15#, 16#00#, 16#25#, 16#65#,
      16#05#, 16#07#, 16#19#, 16#00#, 16#29#, 16#65#,
      16#81#, 16#00#, 16#C0#];

   --  The modifier byte, bit 0 first (HID 1.11, 8.3)
   type Modifier is
     (Left_Ctrl, Left_Shift, Left_Alt, Left_GUI,
      Right_Ctrl, Right_Shift, Right_Alt, Right_GUI);
   type Modifiers is array (Modifier) of Boolean;
   No_Modifiers : constant Modifiers := [others => False];

   --  A key: its code on the keyboard page, 07h, of the HID Usage
   --  Tables (section 10). 0 is no key; 1 to 3 are error codes.
   subtype Usage is Byte range 0 .. 16#65#;
   type Key_Codes is array (1 .. 6) of Usage;

   type Key_Report is record
      Mods : Modifiers := No_Modifiers;
      Keys : Key_Codes := [others => 0];
   end record;

   --  Every key up
   Released : constant Key_Report := (others => <>);

   subtype Report_Bytes is Byte_Array (0 .. 7);

   function Encode (R : Key_Report) return Report_Bytes
     with Post => Encode'Result (1) = 0
                  and then (for all K in 1 .. 6 =>
                              Encode'Result (K + 1) = R.Keys (K));

   --  The key that types C on a US layout, and whether it needs
   --  Shift. The host maps keys to characters by its own layout:
   --  on a German one, the key for 'z' types 'y'.
   procedure Key_For
     (C : Character; Key : out Usage; Shift : out Boolean;
      Found : out Boolean)
     with Post =>
       (if Found then Key >= 4 else Key = 0 and then not Shift);

   --  A key by name: "a" to "z", "0" to "9", "f1" to "f12",
   --  "enter", "esc", "backspace", "tab", "space", "delete",
   --  "home", "end", "pageup", "pagedown", "right", "left", "down"
   --  and "up". 0 if there is no such key.
   function Key_Named (Name : String) return Usage;

   --  The output report: bit 0 Num Lock, bit 1 Caps Lock, bit 2
   --  Scroll Lock (HID 1.11, Appendix B.1)
   type LEDs is record
      Num_Lock    : Boolean := False;
      Caps_Lock   : Boolean := False;
      Scroll_Lock : Boolean := False;
   end record;

   function LEDs_Of (B : Byte) return LEDs is
     ((Num_Lock    => (B and 1) /= 0,
       Caps_Lock   => (B and 2) /= 0,
       Scroll_Lock => (B and 4) /= 0));

   --  The requests the keyboard answers: GET_DESCRIPTOR for its HID
   --  and report descriptors, and the class requests of 7.2
   function Decide (S : Setup_Packet) return Class_Action is
     (if S.Target /= To_Interface then Refuse
      elsif S.Kind = Standard then
        (if S.Request = Get_Descriptor and then S.To_Host
           and then S.Length > 0
           and then High (S.Value) in HID_Type | Report_Type
         then Send_Data
         else Refuse)
      elsif S.Kind /= Class then Refuse
      elsif S.Request in Get_Report | Get_Idle | Get_Protocol then
        (if S.To_Host and then S.Length > 0 then Send_Data
         else Refuse)
      elsif S.Request = Set_Report then
        (if not S.To_Host and then S.Length in 1 .. 8 then Expect_Data
         else Refuse)
      elsif S.Request = Set_Idle then
        (if not S.To_Host and then S.Length = 0 then Status_Only
         else Refuse)
      elsif S.Request = Set_Protocol then
        (if not S.To_Host and then S.Length = 0 and then S.Value <= 1
         then Status_Only
         else Refuse)
      else Refuse);
end Keel.USB.Device.HID;
