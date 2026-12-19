--  SPDX-License-Identifier: Apache-2.0
package body Keel.Telephony.Line_Reader
  with SPARK_Mode
is
   procedure Reset (R : out Reader) is
   begin
      R := (Buffer => [others => ' '], Count => 0,
            After_CR => False, Discarding => False, Dropped => False);
   end Reset;

   procedure Finish
     (R : in out Reader; Line : out String; Last : out Natural;
      Complete : out Boolean; Overflow : out Boolean)
     with Relaxed_Initialization => Line,
          Post => Complete
                and then Last <= Max_Line
                and then (if not Complete then Last = 0
                          and then not Overflow),
          Pre  => Line'First in 1 .. Positive'Last - Max_Line
                  and then Max_Line <= Line'Length
                  and then Line'First <= Positive'Last - Max_Line + 1
                  and then Line'Last >= Max_Line
   is
   begin
      Complete := True;
      pragma Assert (R.Count <= Max_Line);
      Overflow := R.Dropped;
      Last := 0;
      if not R.Dropped then
         Last := R.Count;
         for I in 1 .. R.Count loop
            pragma Loop_Invariant (I in 1 .. R.Count + 1 and then I <= Max_Line);
            declare
               Offset : constant Natural := I - 1;
            begin
               pragma Assert (Offset < Max_Line);
               pragma Assert (Offset <= Max_Line - 1);
               pragma Assert (Line'First <= Positive'Last - Max_Line);
               pragma Assert (Line'First + Offset <= Positive'Last - 1);
               pragma Assert (Line'First + Offset <= Line'Last);
               Line (Line'First + Offset) := R.Buffer (I);
            end;
         end loop;
      end if;
      R.Count := 0;
      R.Discarding := False;
      R.Dropped := False;
   end Finish;

   procedure Push
     (R : in out Reader; C : Character;
      Line : out String; Last : out Natural;
      Complete : out Boolean; Overflow : out Boolean)
   is
   begin
      Complete := False;
      Overflow := False;
      Last := 0;
      if R.After_CR then
         R.After_CR := False;
         if C = Character'Val (10) then
            --  The previous CR already finished the line. Swallow its
            --  optional LF rather than emitting a spurious blank line.
            Complete := False;
            Last := 0;
            Overflow := False;
            return;
         end if;
      end if;
      if C = Character'Val (13) or else C = Character'Val (10) then
         if C = Character'Val (13) then
            R.After_CR := True;
         end if;
         Finish (R, Line, Last, Complete, Overflow);
      elsif R.Discarding or else R.Count = Max_Line then
         R.Discarding := True;
         R.Dropped := True;
      else
         R.Count := R.Count + 1;
         R.Buffer (R.Count) := C;
      end if;
   end Push;

   function Is_Empty (R : Reader) return Boolean is
     (R.Count = 0 and then not R.Discarding and then not R.Dropped);
end Keel.Telephony.Line_Reader;
