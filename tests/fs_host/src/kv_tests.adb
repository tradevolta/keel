--  SPDX-License-Identifier: Apache-2.0
--  The key/value store: the basics, wear over many compactions, and
--  a power cut at every unit the store programs and every erase
with Host_Tools;
with Ada.Text_IO;  use Ada.Text_IO;
with Interfaces;   use Interfaces;
with Keel.Flash;
with Keel.FS;      use Keel.FS;
with Keel.FS.KV;
with Cuts;
with Sim_Flash;

package body KV_Tests is
   package Two is new Sim_Flash (4_096, 2);
   package Two_Sig is new Keel.Flash.Region_Signature
     (4_096, 2, Two.Read, Two.Program, Two.Erase);
   package KV2 is new Keel.FS.KV (Two_Sig);

   package Four is new Sim_Flash (4_096, 4);
   package Four_Sig is new Keel.Flash.Region_Signature
     (4_096, 4, Four.Read, Four.Program, Four.Erase);
   package KV4 is new Keel.FS.KV (Four_Sig);

   Failed : Natural := 0;

   procedure Check (Cond : Boolean; What : String) is
   begin
      if not Cond then
         Put_Line ("FAIL: " & What);
         Failed := Failed + 1;
      end if;
   end Check;

   function Bytes (S : String) return Byte_Array is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for I in R'Range loop
         R (I) := Character'Pos (S (S'First + I));
      end loop;
      return R;
   end Bytes;

   function Image (N : Natural) return String is
      S : constant String := N'Image;
   begin
      return S (S'First + 1 .. S'Last);
   end Image;

   function Get (S : KV2.Store; Key : String) return String is
      V    : KV2.Value_Buffer;
      Len  : Natural;
      Stat : Result;
   begin
      KV2.Get (S, Key, V, Len, Stat);
      if Stat /= Ok then
         return "<" & Stat'Image & ">";
      end if;
      declare
         R : String (1 .. Len);
      begin
         for I in R'Range loop
            R (I) := Character'Val (V (I - 1));
         end loop;
         return R;
      end;
   end Get;

   procedure Basics is
      S    : KV2.Store;
      Stat : Result;
      Seen : Natural := 0;

      procedure Visit (Key : String; Value : Byte_Array) is
      begin
         Seen := Seen + 1;
         Check (Key = "period" and then Value'Length = 2,
                "iterate sees only period");
      end Visit;
      procedure Each is new KV2.Iterate (Visit);
   begin
      Cuts.Seed (7);
      Two.Scramble;
      KV2.Mount (S, Stat);
      Check (Stat = Ok and then KV2.Generation (S) = 1,
             "a scrambled region is formatted");
      KV2.Put (S, "period", Bytes ("10"), Stat);
      KV2.Put (S, "name", Bytes ("pico-logger"), Stat);
      Check (Get (S, "period") = "10", "get period");
      Check (Get (S, "name") = "pico-logger", "get name");
      KV2.Put (S, "period", Bytes ("60"), Stat);
      KV2.Put (S, "period", Bytes ("10"), Stat);
      KV2.Delete (S, "name", Stat);
      Check (Get (S, "name") = "<NOT_FOUND>", "deleted");
      Check (Get (S, "nothing") = "<NOT_FOUND>", "never there");
      KV2.Put (S, "", Bytes ("x"), Stat);
      Check (Stat = Bad_Name, "empty key refused");
      KV2.Put (S, "seventeen-chars-k", Bytes ("x"), Stat);
      Check (Stat = Bad_Name, "long key refused");
      Each (S);
      Check (Seen = 1, "one live key");
      declare
         Again : KV2.Store;
      begin
         KV2.Mount (Again, Stat);
         Check (Stat = Ok and then Get (Again, "period") = "10"
                and then Get (Again, "name") = "<NOT_FOUND>",
                "the same after a remount");
         Host_Tools.Say ("kv basics: 5 records, " & Image (KV2.Used (Again))
                   & " of" & KV2.Capacity'Image & " bytes used, "
                   & "remount ok");
      end;
   end Basics;

   --  The boot counter written 5 000 times: the sectors take turns
   procedure Wear is
      S2, S4 : KV2.Store;
      T4     : KV4.Store;
      Stat   : Result;
   begin
      KV2.Format (S2, Stat);
      Two.Erases := [others => 0];
      for N in 1 .. 5_000 loop
         KV2.Put (S2, "boot", Bytes (Image (N)), Stat);
         Check (Stat = Ok, "put boot" & N'Image);
      end loop;
      KV2.Mount (S4, Stat);
      Check (Get (S4, "boot") = "5000", "boot is 5000");
      Check (Two.Overwrites = 0, "never programmed over data");
      Check (abs (Two.Erases (0) - Two.Erases (1)) <= 1,
             "two sectors erased evenly");
      Host_Tools.Say ("kv wear, 2 sectors: 5000 puts, generation"
                & KV2.Generation (S4)'Image & ", erases"
                & Two.Erases (0)'Image & " and" & Two.Erases (1)'Image);

      KV4.Format (T4, Stat);
      Four.Erases := [others => 0];
      for N in 1 .. 5_000 loop
         KV4.Put (T4, "boot", Bytes (Image (N)), Stat);
      end loop;
      Check (Four.Overwrites = 0, "4: never programmed over data");
      Check (Natural'Max (Natural'Max (Four.Erases (0), Four.Erases (1)),
                          Natural'Max (Four.Erases (2), Four.Erases (3)))
             - Natural'Min (Natural'Min (Four.Erases (0), Four.Erases (1)),
                            Natural'Min (Four.Erases (2), Four.Erases (3)))
             <= 1, "four sectors erased evenly");
      Host_Tools.Say ("kv wear, 4 sectors: erases" & Four.Erases (0)'Image
                & Four.Erases (1)'Image & Four.Erases (2)'Image
                & Four.Erases (3)'Image);
   end Wear;

   --  The power-cut sweep. A fixed run of puts and deletes over three
   --  keys, long enough to compact several times. For every k from 0
   --  up, power lasts k units, then the store is mounted again: each
   --  key must hold its value from before the op that was cut, or
   --  (the key that op wrote) from after it.
   Keys : constant array (0 .. 2) of String (1 .. 4) :=
     ["temp", "rate", "name"];
   Op_Count : constant := 600;

   type Model is array (0 .. 2) of Integer;   --  -1: no value

   --  What op J leaves in the model
   procedure Step (J : Positive; M : in out Model) is
   begin
      M (J mod 3) := (if J mod 37 = 0 then -1 else J);
   end Step;

   procedure Apply (S : in out KV2.Store; J : Positive;
                    M : in out Model; Stat : out Result)
   is
      K : constant Natural := J mod 3;
   begin
      if J mod 37 = 0 then
         KV2.Delete (S, Keys (K), Stat);
      else
         KV2.Put (S, Keys (K), Bytes ("value-" & Image (J)
                  & (1 .. J mod 40 => '.')), Stat);
      end if;
      Step (J, M);
   end Apply;

   function Expect (J : Integer) return String is
     (if J < 0 then "<NOT_FOUND>"
      else "value-" & Image (J) & (1 .. J mod 40 => '.'));

   procedure Sweep is
      Start      : Two.Memory;
      S          : KV2.Store;
      Stat       : Result;
      M          : Model;
      Total      : Natural;
      Old_Kept   : Natural := 0;
      New_Kept   : Natural := 0;
      In_Compact : Natural := 0;
      Torn_Seen  : Natural := 0;
   begin
      Cuts.Seed (2026);
      KV2.Format (S, Stat);
      Start := Two.Mem;
      Two.Spent := 0;
      M := [others => -1];
      for J in 1 .. Op_Count loop
         Apply (S, J, M, Stat);
      end loop;
      Total := Two.Spent;
      Check (KV2.Generation (S) >= 3, "the run compacts");

      for K in 0 .. Total - 1 loop
         Two.Mem := Start;
         Two.Budget := K;
         declare
            Live   : KV2.Store;
            After  : KV2.Store;
            Before : Model := [others => -1];
            Cut_J  : Natural := 0;
            Gen    : Unsigned_32 := 0;
         begin
            KV2.Mount (Live, Stat);
            begin
               for J in 1 .. Op_Count loop
                  Cut_J := J;
                  Gen := KV2.Generation (Live);
                  M := Before;
                  Apply (Live, J, M, Stat);
                  Before := M;
               end loop;
               Cut_J := 0;
            exception
               when Cuts.Power_Cut => null;
            end;
            Two.Budget := -1;
            Check (Cut_J /= 0, "cut" & K'Image & " happened");
            KV2.Mount (After, Stat);
            Check (Stat = Ok, "mount after cut" & K'Image);
            if KV2.Torn_Records (After) > 0 then
               Torn_Seen := Torn_Seen + 1;
            end if;
            for I in Keys'Range loop
               declare
                  Got : constant String := Get (After, Keys (I));
               begin
                  if I = Cut_J mod 3 then
                     --  The key being written: old or new, nothing else
                     M := Before;
                     Step (Cut_J, M);
                     if Got = Expect (Before (I)) then
                        Old_Kept := Old_Kept + 1;
                     elsif Got = Expect (M (I)) then
                        New_Kept := New_Kept + 1;
                     else
                        Check (False, "cut" & K'Image & ": " & Keys (I)
                               & " = " & Got);
                     end if;
                  else
                     Check (Got = Expect (Before (I)),
                            "cut" & K'Image & ": " & Keys (I)
                            & " = " & Got & ", not "
                            & Expect (Before (I)));
                  end if;
               end;
            end loop;
            if KV2.Generation (After) /= Gen then
               In_Compact := In_Compact + 1;
            end if;
            --  And the store carries on
            KV2.Put (After, "temp", Bytes ("after"), Stat);
            Check (Stat = Ok and then Get (After, "temp") = "after",
                   "put after cut" & K'Image);
         end;
      end loop;
      Check (Two.Overwrites = 0, "sweep: never programmed over data");
      Host_Tools.Say ("kv power cuts:" & Total'Image & " cut points in"
                & Op_Count'Image & " ops, every key old or new: "
                & Image (Old_Kept) & " old," & New_Kept'Image
                & " new; torn records found after" & Torn_Seen'Image
                & " cuts; " & Image (In_Compact)
                & " cuts finished a compaction");
   end Sweep;

   procedure Run (Failures : in out Natural) is
   begin
      Basics;
      Wear;
      Sweep;
      Failures := Failures + Failed;
   end Run;
end KV_Tests;
