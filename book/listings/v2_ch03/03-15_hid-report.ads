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
