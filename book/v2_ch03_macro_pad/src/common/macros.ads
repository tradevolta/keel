--  SPDX-License-Identifier: Apache-2.0
--  The four macro keys: what each one does, a chord such as
--  "ctrl+c" or a line of text to type, and the buttons sampled once
--  a millisecond and debounced. A press fires its macro once.
with Keel.GPIO;            use Keel.GPIO;
with Keel.USB.Device.HID;  use Keel.USB.Device.HID;

package Macros is
   subtype Button is Positive range 1 .. 4;
   Max_Spec : constant := 40;

   type Action is (Chord, Text);

   type Macro is record
      Kind   : Action    := Chord;
      Mods   : Modifiers := No_Modifiers;
      Key    : Usage     := 0;
      --  The chord as typed, or the text
      Spec   : String (1 .. Max_Spec) := [others => ' '];
      Length : Natural range 0 .. Max_Spec := 0;
   end record;

   --  "ctrl+c", "ctrl+shift+t", "gui+r", "f5": modifiers (ctrl,
   --  shift, alt, gui), then one key by Key_Named's names. OK is
   --  False for anything else.
   procedure Parse_Chord
     (Spec : String; M : out Macro; OK : out Boolean);

   --  Text to type, cut at Max_Spec characters
   function Text_Macro (S : String) return Macro;

   --  "ctrl+c", or type "Hello"
   function Image (M : Macro) return String;

   procedure Set (B : Button; M : Macro);
   function Get (B : Button) return Macro;

   --  Queue B's macro on the keyboard. Queued is False when the
   --  keyboard's queue had no room, or no host has configured it.
   procedure Fire (B : Button; Queued : out Boolean);

   --  One raw sample of each button, Low while pressed, once a
   --  millisecond. Five samples in a row make a change.
   type Levels is array (Button) of Level;
   procedure Sample (Raw : Levels);
   --  Presses, and those the keyboard couldn't queue
   function Presses (B : Button) return Natural;
   function Missed (B : Button) return Natural;
   function Is_Down (B : Button) return Boolean;
end Macros;
