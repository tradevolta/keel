   Pattern : constant Interfaces.Unsigned_32 := 16#A5A5_A5A5#;

   --  A stack of up to 16 million words, 64 MB
   subtype Word_Index is Integer range 1 .. 2**24;

   type Words is array (Word_Index range <>) of Interfaces.Unsigned_32;

   --  Paint the lowest Count words
   procedure Paint (Stack : in out Words; Count : Natural)
     with Pre  => Count <= Stack'Length,
          Post => (for all I in Stack'First .. Stack'First + Count - 1
                   => Stack (I) = Pattern)
                  and then (for all I
                              in Stack'First + Count .. Stack'Last
                            => Stack (I) = Stack'Old (I));

   --  How many words from the low end are still painted
   function Untouched (Stack : Words) return Natural
     with Post => Untouched'Result <= Stack'Length
                  and then (for all I in
                              Stack'First ..
                                Stack'First + Untouched'Result - 1
                            => Stack (I) = Pattern)
                  and then (Untouched'Result = Stack'Length
                            or else
                              Stack (Stack'First + Untouched'Result)
                              /= Pattern);

   --  The most the stack has used, in bytes
   function Used_Bytes (Stack : Words) return Natural
     with Post => Used_Bytes'Result =
                    (Stack'Length - Untouched (Stack)) * 4;
end Keel.Exec.Stack;
