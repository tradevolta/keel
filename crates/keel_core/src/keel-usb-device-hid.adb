--  SPDX-License-Identifier: Apache-2.0
package body Keel.USB.Device.HID
  with SPARK_Mode
is
   --  1, 2, 4 ... 128: the bit of each modifier
   function Bit (M : Modifiers; K : Modifier) return Byte is
     (if M (K) then 2**Modifier'Pos (K) else 0);

   function Encode (R : Key_Report) return Report_Bytes is
     ([Bit (R.Mods, Left_Ctrl) + Bit (R.Mods, Left_Shift)
       + Bit (R.Mods, Left_Alt) + Bit (R.Mods, Left_GUI)
       + Bit (R.Mods, Right_Ctrl) + Bit (R.Mods, Right_Shift)
       + Bit (R.Mods, Right_Alt) + Bit (R.Mods, Right_GUI),
       0, R.Keys (1), R.Keys (2), R.Keys (3), R.Keys (4),
       R.Keys (5), R.Keys (6)]);

   --  Shifted digits on a US keyboard, in the order of the keys
   --  1 to 9 and 0: usages 1Eh to 27h
   Shifted_Digits : constant String := "!@#$%^&*()";

   --  Punctuation from usage 2Dh to 38h, unshifted and shifted;
   --  a space where the key types no character (32h, the non-US #)
   Plain   : constant String := "-=[]\ ;'`,./";
   Shifted : constant String := "_+{}| :""~<>?";

   procedure Key_For
     (C : Character; Key : out Usage; Shift : out Boolean;
      Found : out Boolean) is
   begin
      Key := 0;
      Shift := False;
      Found := True;
      case C is
         when 'a' .. 'z' =>
            Key := 4 + (Character'Pos (C) - Character'Pos ('a'));
         when 'A' .. 'Z' =>
            Key := 4 + (Character'Pos (C) - Character'Pos ('A'));
            Shift := True;
         when '1' .. '9' =>
            Key := 16#1E# + (Character'Pos (C) - Character'Pos ('1'));
         when '0' =>
            Key := 16#27#;
         when ASCII.CR | ASCII.LF =>
            Key := 16#28#;
         when ASCII.ESC =>
            Key := 16#29#;
         when ASCII.BS =>
            Key := 16#2A#;
         when ASCII.HT =>
            Key := 16#2B#;
         when ' ' =>
            Key := 16#2C#;
         when others =>
            Found := False;
            for I in Shifted_Digits'Range loop
               if Shifted_Digits (I) = C then
                  Key := Usage (16#1E# + (I - Shifted_Digits'First));
                  Shift := True;
                  Found := True;
               end if;
            end loop;
            for I in Plain'Range loop
               if C /= ' ' and then Plain (I) = C then
                  Key := Usage (16#2D# + (I - Plain'First));
                  Found := True;
               elsif C /= ' ' and then Shifted (I) = C then
                  Key := Usage (16#2D# + (I - Shifted'First));
                  Shift := True;
                  Found := True;
               end if;
            end loop;
      end case;
   end Key_For;

   --  F1 to F12 are 3Ah to 45h
   function Function_Key (Name : String) return Usage is
     (if Name'Length = 2 and then Name (Name'First + 1) in '1' .. '9'
      then 16#3A# + (Character'Pos (Name (Name'First + 1)) - 49)
      elsif Name'Length = 3 and then Name (Name'First + 1) = '1'
        and then Name (Name'First + 2) in '0' .. '2'
      then 16#43# + (Character'Pos (Name (Name'First + 2)) - 48)
      else 0)
     with Pre =>
       Name'Length in 2 .. 3 and then Name'Last < Natural'Last;

   function Key_Named (Name : String) return Usage is
   begin
      if Name'Length = 1 then
         declare
            Key   : Usage;
            Shift : Boolean;
            Found : Boolean;
         begin
            Key_For (Name (Name'First), Key, Shift, Found);
            return (if Found and then not Shift then Key else 0);
         end;
      elsif Name'Length in 2 .. 3 and then Name'Last < Natural'Last
        and then Name (Name'First) = 'f'
      then
         return Function_Key (Name);
      end if;
      return
        (if Name = "enter" then 16#28#
         elsif Name = "esc" then 16#29#
         elsif Name = "backspace" then 16#2A#
         elsif Name = "tab" then 16#2B#
         elsif Name = "space" then 16#2C#
         elsif Name = "home" then 16#4A#
         elsif Name = "pageup" then 16#4B#
         elsif Name = "delete" then 16#4C#
         elsif Name = "end" then 16#4D#
         elsif Name = "pagedown" then 16#4E#
         elsif Name = "right" then 16#4F#
         elsif Name = "left" then 16#50#
         elsif Name = "down" then 16#51#
         elsif Name = "up" then 16#52#
         else 0);
   end Key_Named;
end Keel.USB.Device.HID;
