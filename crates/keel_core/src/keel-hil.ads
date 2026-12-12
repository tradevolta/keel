--  SPDX-License-Identifier: Apache-2.0
--  Keel.HIL: the tester's replies, read by the rig's runner. The
--  tester answers each command with one line: "ok", "ok N" with a
--  measurement N, or "err REASON". Anything else on the line is the
--  shell's echo or prompt, which the runner skips.
package Keel.HIL
  with Pure, SPARK_Mode
is
   Max_Value : constant := 999_999_999;
   subtype Value is Natural range 0 .. Max_Value;

   type Reply_Kind is (Ok, Err, None);

   type Reply is record
      Kind : Reply_Kind := None;
      Has_Value : Boolean := False;
      N : Value := 0;
   end record;

   --  "ok" and "ok 1234" are Ok, the second with N = 1234; "err ..."
   --  is Err; anything else, including "ok" with a bad number or one
   --  longer than nine digits, is None
   function Parse_Reply (Line : String) return Reply
     with Post =>
       (if Parse_Reply'Result.Kind /= Ok
        then not Parse_Reply'Result.Has_Value);

   --  Is a measurement inside the closed range Low .. High?
   function Within (N, Low, High : Value) return Boolean is
     (N in Low .. High);
end Keel.HIL;
