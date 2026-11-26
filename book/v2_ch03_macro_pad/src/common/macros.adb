--  SPDX-License-Identifier: Apache-2.0
with Keel.GPIO.Debounce; use Keel.GPIO.Debounce;
with Keel.USB;
with Pad_USB;

package body Macros is
   use type Keel.USB.Byte;
   function Lower (S : String) return String is
      R : String := S;
   begin
      for C of R loop
         if C in 'A' .. 'Z' then
            C := Character'Val (Character'Pos (C) + 32);
         end if;
      end loop;
      return R;
   end Lower;

   procedure Parse_Chord
     (Spec : String; M : out Macro; OK : out Boolean)
   is
      S     : constant String := Lower (Spec);
      First : Positive := S'First;
   begin
      M := (Kind => Chord, others => <>);
      OK := False;
      if S'Length not in 1 .. Max_Spec then
         return;
      end if;
      M.Spec (1 .. S'Length) := S;
      M.Length := S'Length;
      --  Every word before a '+' is a modifier
      for I in S'Range loop
         if S (I) = '+' then
            declare
               Name : constant String := S (First .. I - 1);
            begin
               if Name = "ctrl" then
                  M.Mods (Left_Ctrl) := True;
               elsif Name = "shift" then
                  M.Mods (Left_Shift) := True;
               elsif Name = "alt" then
                  M.Mods (Left_Alt) := True;
               elsif Name = "gui" then
                  M.Mods (Left_GUI) := True;
               else
                  return;
               end if;
            end;
            First := I + 1;
         end if;
      end loop;
      if First > S'Last then
         return;
      end if;
      M.Key := Key_Named (S (First .. S'Last));
      OK := M.Key /= 0;
   end Parse_Chord;

   function Text_Macro (S : String) return Macro is
      N : constant Natural := Natural'Min (S'Length, Max_Spec);
      M : Macro := (Kind => Text, Length => N, others => <>);
   begin
      M.Spec (1 .. N) := S (S'First .. S'First + N - 1);
      return M;
   end Text_Macro;

   function Image (M : Macro) return String is
     (if M.Kind = Chord then M.Spec (1 .. M.Length)
      else "type """ & M.Spec (1 .. M.Length) & """");

   function Chord_Of (Spec : String) return Macro is
      M  : Macro;
      OK : Boolean;
   begin
      Parse_Chord (Spec, M, OK);
      pragma Assert (OK);
      return M;
   end Chord_Of;

   --  Copy, paste, undo, and a line of text
   Table : array (Button) of Macro :=
     [Chord_Of ("ctrl+c"), Chord_Of ("ctrl+v"), Chord_Of ("ctrl+z"),
      Text_Macro ("Hello from Keel")];

   procedure Set (B : Button; M : Macro) is
   begin
      Table (B) := M;
   end Set;

   function Get (B : Button) return Macro is (Table (B));

   procedure Fire (B : Button; Queued : out Boolean) is
      M     : Macro renames Table (B);
      Count : Natural;
   begin
      if not Pad_USB.Keys.Is_Ready then
         Queued := False;
      elsif M.Kind = Chord then
         Pad_USB.Keys.Press (M.Mods, M.Key, Queued);
      else
         Pad_USB.Keys.Type_Text (M.Spec (1 .. M.Length), Count);
         Queued := Count = M.Length;
      end if;
   end Fire;

   subtype Five is Debouncer (5);
   Buttons : array (Button) of Five;
   Started : Boolean := False;
   Count   : array (Button) of Natural := [others => 0];
   Lost    : array (Button) of Natural := [others => 0];

   procedure Sample (Raw : Levels) is
      Changed : Boolean;
      Queued  : Boolean;
   begin
      if not Started then
         --  Released, the pull-up holds a button's pin high
         for D of Buttons loop
            Reset (D, High);
         end loop;
         Started := True;
      end if;
      for B in Button loop
         Sample (Buttons (B), Raw (B), Changed);
         if Changed and then Stable (Buttons (B)) = Low then
            Count (B) := Count (B) + 1;
            Fire (B, Queued);
            if not Queued then
               Lost (B) := Lost (B) + 1;
            end if;
         end if;
      end loop;
   end Sample;

   function Presses (B : Button) return Natural is (Count (B));
   function Missed (B : Button) return Natural is (Lost (B));
   function Is_Down (B : Button) return Boolean is
     (Started and then Stable (Buttons (B)) = Low);
end Macros;
