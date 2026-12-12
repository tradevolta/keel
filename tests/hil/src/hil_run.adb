--  SPDX-License-Identifier: Apache-2.0
--  hil_run [--sim] [--dut PORT] [--tester PORT] PLAN...
--  Runs each plan's steps on the rig and prints one TAP line a step.
--  A plan is a text file, one step a line ("#" starts a comment):
--    flash CRATE          put the book project CRATE on the board
--    expect TEXT          a console line containing TEXT, within 5 s
--    send TEXT            type TEXT on the board's console
--    tap                  read the board's TAP; pass if it passed
--    tester CMD           the tester answers "ok"
--    tester CMD LOW HIGH  ... "ok N", with N in LOW .. HIGH
--  With no PLAN, hil_run --sim runs every plan in tests/hil/plans,
--  from the repository's top: what tools/ci-build does.
--  Exit status 0 if every step passed.
with Ada.Command_Line;      use Ada.Command_Line;
with Ada.Strings.Fixed;     use Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Ada.Containers.Vectors;
with Ada.Directories;
with Ada.Containers.Generic_Array_Sort;
with Keel.HIL;              use Keel.HIL;
with Keel.Test.TAP;
with Rig;                   use Rig;

procedure Hil_Run is
   package Out_TAP is new Keel.Test.TAP (Ada.Text_IO.Put_Line);
   package In_TAP renames Out_TAP;
   use type In_TAP.Line_Kind;

   package Step_Lists is new Ada.Containers.Vectors
     (Positive, Unbounded_String);
   Steps : Step_Lists.Vector;

   Simulate : Boolean := False;
   DUT_Port : Unbounded_String := To_Unbounded_String ("/dev/ttyACM0");
   Tester_Port : Unbounded_String :=
     To_Unbounded_String ("/dev/ttyACM1");
   Run : Out_TAP.Run;

   procedure Load (Path : String) is
      F : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Open (F, Ada.Text_IO.In_File, Path);
      while not Ada.Text_IO.End_Of_File (F) loop
         declare
            L : constant String := Trim (Ada.Text_IO.Get_Line (F),
                                         Ada.Strings.Both);
         begin
            if L'Length > 0 and then L (L'First) /= '#' then
               Steps.Append (To_Unbounded_String (L));
            end if;
         end;
      end loop;
      Ada.Text_IO.Close (F);
   end Load;

   --  Every *.plan in Dir, in name order
   procedure Load_All (Dir : String) is
      use Ada.Directories;
      type Names is array (Positive range <>) of Unbounded_String;
      procedure Sort is new Ada.Containers.Generic_Array_Sort
        (Positive, Unbounded_String, Names);
      Found : Names (1 .. 100);
      N : Natural := 0;
      Search : Search_Type;
      E : Directory_Entry_Type;
   begin
      Start_Search (Search, Dir, "*.plan", [Ordinary_File => True,
                                            others => False]);
      while More_Entries (Search) and then N < Found'Last loop
         Get_Next_Entry (Search, E);
         N := N + 1;
         Found (N) := To_Unbounded_String (Full_Name (E));
      end loop;
      End_Search (Search);
      Sort (Found (1 .. N));
      for F of Found (1 .. N) loop
         Load (To_String (F));
      end loop;
   end Load_All;

   --  The rest of S after its first word, and that word
   function First_Word (S : String) return String is
     (if Index (S, " ") = 0 then S
      else S (S'First .. Index (S, " ") - 1));
   function Rest (S : String) return String is
     (if Index (S, " ") = 0 then ""
      else Trim (S (Index (S, " ") + 1 .. S'Last), Ada.Strings.Left));

   --  Wait for a line from B that Accept_Line takes; False if none
   --  came in Timeout_Ms
   generic
      with function Accept_Line (L : String) return Boolean;
   function Wait_For (B : Board; Timeout_Ms : Positive) return Boolean;

   function Wait_For (B : Board; Timeout_Ms : Positive) return Boolean
   is
      Line : String (1 .. 200);
      Last : Natural;
      Got : Boolean;
   begin
      loop
         Receive (B, Line, Last, Got, Timeout_Ms);
         if not Got then
            return False;
         elsif Accept_Line (Line (1 .. Last)) then
            return True;
         end if;
      end loop;
   end Wait_For;

   function Expect (Text : String) return Boolean is
      function Has (L : String) return Boolean is (Index (L, Text) > 0);
      function Wait is new Wait_For (Has);
   begin
      return Wait (DUT, 5_000);
   end Expect;

   --  Read the board's TAP up to its summary: every check ok, and as
   --  many as the plan said
   function Collect_TAP return Boolean is
      Planned, Passed, Failed : Natural := 0;
      function Take (L : String) return Boolean is
      begin
         case In_TAP.Classify (L) is
            when In_TAP.Plan => Planned := In_TAP.Plan_Count (L);
            when In_TAP.Pass => Passed := Passed + 1;
            when In_TAP.Fail => Failed := Failed + 1;
            when others => null;
         end case;
         return Index (L, "# passed") = L'First;
      end Take;
      function Wait is new Wait_For (Take);
   begin
      return Wait (DUT, 5_000)
        and then Failed = 0 and then Passed = Planned
        and then Planned > 0;
   end Collect_TAP;

   --  "tester CMD [LOW HIGH]"
   function Ask_Tester (Args : String) return Boolean is
      R : Reply;
      Words : array (1 .. 8) of Unbounded_String;
      N : Natural := 0;
      S : Unbounded_String := To_Unbounded_String (Args);
      function Take (L : String) return Boolean is
      begin
         R := Parse_Reply (L);
         return R.Kind /= None;
      end Take;
      function Wait is new Wait_For (Take);
   begin
      while Length (S) > 0 and then N < Words'Last loop
         N := N + 1;
         Words (N) := To_Unbounded_String (First_Word (To_String (S)));
         S := To_Unbounded_String (Rest (To_String (S)));
      end loop;
      declare
         Has_Range : constant Boolean := N >= 3
           and then (for all C of To_String (Words (N)) =>
                       C in '0' .. '9')
           and then (for all C of To_String (Words (N - 1)) =>
                       C in '0' .. '9');
         Cmd_Words : constant Natural :=
           (if Has_Range then N - 2 else N);
         Cmd : Unbounded_String;
      begin
         for I in 1 .. Cmd_Words loop
            Cmd := Cmd & (if I > 1 then " " else "") & Words (I);
         end loop;
         Send (Tester, To_String (Cmd));
         if not Wait (Tester, 12_000) or else R.Kind /= Ok then
            return False;
         elsif not Has_Range then
            return True;
         end if;
         return R.Has_Value and then Within
           (R.N, Natural'Value (To_String (Words (N - 1))),
            Natural'Value (To_String (Words (N))));
      end;
   end Ask_Tester;

   function Do_Step (S : String) return Boolean is
      W : constant String := First_Word (S);
      A : constant String := Rest (S);
   begin
      if W = "flash" then
         return Flash (A);
      elsif W = "expect" then
         return Expect (A);
      elsif W = "send" then
         Send (DUT, A);
         return True;
      elsif W = "tap" then
         return Collect_TAP;
      elsif W = "tester" then
         return Ask_Tester (A);
      else
         return False;
      end if;
   end Do_Step;

   I : Positive := 1;
begin
   while I <= Argument_Count loop
      if Argument (I) = "--sim" then
         Simulate := True;
      elsif Argument (I) = "--dut" and then I < Argument_Count then
         I := I + 1;
         DUT_Port := To_Unbounded_String (Argument (I));
      elsif Argument (I) = "--tester" and then I < Argument_Count then
         I := I + 1;
         Tester_Port := To_Unbounded_String (Argument (I));
      else
         Load (Argument (I));
      end if;
      I := I + 1;
   end loop;
   if Steps.Is_Empty then
      Simulate := True;
      Load_All ("tests/hil/plans");
   end if;
   Open (To_String (DUT_Port), To_String (Tester_Port), Simulate);
   Out_TAP.Start (Run, Natural (Steps.Length));
   if Simulate then
      Out_TAP.Note (Run, "simulated rig: models, not boards");
   end if;
   for S of Steps loop
      declare
         T : constant String := To_String (S);
      begin
         Out_TAP.Check
           (Run, Do_Step (T),
            T (T'First .. T'First + Natural'Min (T'Length, 60) - 1));
      end;
   end loop;
   Out_TAP.Finish (Run);
   Close;
   if not Out_TAP.Passed (Run) then
      Set_Exit_Status (1);
   end if;
end Hil_Run;
