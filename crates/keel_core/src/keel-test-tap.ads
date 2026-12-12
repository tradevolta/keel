--  SPDX-License-Identifier: Apache-2.0
--  Keel.Test.TAP: a test run that prints the Test Anything Protocol,
--  version 14: a plan line "1..N", then "ok N - name" or "not ok N -
--  name" for each check, and "#" lines for notes. It needs no heap,
--  no exceptions and no Text_IO, so the same checks run on the host
--  and on a board, printing through Put_Line. Classify reads such a
--  line back, for the rig that collects a board's results.
generic
   with procedure Put_Line (Line : String);
package Keel.Test.TAP
  with SPARK_Mode
is
   Max_Checks : constant := 9_999;
   subtype Count is Natural range 0 .. Max_Checks;

   type Run is private;

   --  Print the version and the plan: Planned checks will follow
   procedure Start (R : out Run; Planned : Count)
     with Post => Done (R) = 0 and then Failed (R) = 0
                  and then TAP.Planned (R) = Planned;

   --  Check number Done (R) + 1: "ok" if Passed, "not ok" if not
   procedure Check (R : in out Run; Passed : Boolean; Name : String)
     with Pre  => Done (R) < Max_Checks and then Name'Length <= 60
                  and then Failed (R) <= Done (R),
          Post => Done (R) = Done (R'Old) + 1
                  and then Planned (R) = Planned (R'Old)
                  and then Failed (R) =
                    Failed (R'Old) + (if Passed then 0 else 1)
                  and then Failed (R) <= Done (R);

   --  Check number Done (R) + 1, not run: "ok N - name # SKIP why"
   procedure Skip (R : in out Run; Name, Why : String)
     with Pre  => Done (R) < Max_Checks and then Name'Length <= 60
                  and then Why'Length <= 60
                  and then Failed (R) <= Done (R),
          Post => Done (R) = Done (R'Old) + 1
                  and then Planned (R) = Planned (R'Old)
                  and then Failed (R) = Failed (R'Old)
                  and then Failed (R) <= Done (R);

   --  A "#" line
   procedure Note (R : Run; Text : String)
     with Pre => Text'Length <= 70;

   --  A "# passed X of Y" summary; a note if Done differs from the
   --  plan, which counts as a failure
   procedure Finish (R : Run)
     with Pre => Failed (R) <= Done (R);

   function Done (R : Run) return Count;
   function Failed (R : Run) return Count;
   function Planned (R : Run) return Count;

   --  All planned checks run, and none failed
   function Passed (R : Run) return Boolean is
     (Done (R) = Planned (R) and then Failed (R) = 0);

   --  What a line of TAP is, for a reader
   type Line_Kind is (Version, Plan, Pass, Fail, Comment, Other);
   function Classify (Line : String) return Line_Kind;

   --  The plan's count in a "1..N" line; 0 if it isn't one
   function Plan_Count (Line : String) return Count;

   --  The decimal digits of N, no space
   function Image (N : Count) return String
     with Post => Image'Result'Length in 1 .. 4
                  and then Image'Result'First = 1;
private
   type Run is record
      Planned : Count := 0;
      Done : Count := 0;
      Failed : Count := 0;
   end record;

   function Done (R : Run) return Count is (R.Done);
   function Failed (R : Run) return Count is (R.Failed);
   function Planned (R : Run) return Count is (R.Planned);
end Keel.Test.TAP;
