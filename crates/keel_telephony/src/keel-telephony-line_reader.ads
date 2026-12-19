--  SPDX-License-Identifier: Apache-2.0
--  Keel.Telephony.Line_Reader: bounded AT line framing. CR, LF and
--  CR LF end a line. An oversized line is discarded through its end,
--  reported once as Overflow, and the next line starts cleanly.
generic
   Max_Line : Positive;
package Keel.Telephony.Line_Reader
  with Pure, SPARK_Mode
is
   type Reader is private;

   procedure Reset (R : out Reader);

   --  Consume one received character. Complete is true only when a
   --  line has ended. Last is zero for a blank or discarded line.
   --  A discarded line has Last zero and Overflow true; its partial
   --  bytes are not exposed.
   procedure Push
     (R : in out Reader; C : Character;
      Line : out String; Last : out Natural;
      Complete : out Boolean; Overflow : out Boolean)
     with Pre  => Line'First in 1 .. Positive'Last - Max_Line
          and then Max_Line <= Line'Length
          and then Line'First <= Positive'Last - Max_Line + 1
          and then Line'Last >= Max_Line,
          Relaxed_Initialization => Line,
          Post => Last <= Max_Line
                  and then (if not Complete then Last = 0
                            and then not Overflow);

   --  No characters are buffered. A prompt is detected at this
   --  boundary, before its trailing space enters the line buffer.
   function Is_Empty (R : Reader) return Boolean;
private
   type Reader is record
      Buffer    : String (1 .. Max_Line);
      Count     : Natural range 0 .. Max_Line := 0;
      After_CR  : Boolean := False;
      Discarding : Boolean := False;
      Dropped   : Boolean := False;
   end record;
end Keel.Telephony.Line_Reader;
