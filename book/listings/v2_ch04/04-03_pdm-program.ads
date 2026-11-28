   Cycles_Per_Bit : constant := 2;

   Code : constant Program :=
     (Last => 1,
      Code =>
        [Nop (Side => 0),
         In_From (Pins, 1, Side => 1)],
      Wrap_Target => 0,
      Wrap => 1,
      Side_Bits => 1,
      Side_Optional => False);
end Keel.PIO.PDM_In_Program;
