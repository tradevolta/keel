   Cycles_Per_Bit : constant := 2;

   --  Side-set values: LRCLK and BCLK
   Left_Low : constant := 2#00#;
   Left_High : constant := 2#01#;
   Right_Low : constant := 2#10#;
   Right_High : constant := 2#11#;

   --  Labels
   Left_Loop : constant Address := 0;
   Right_Loop : constant Address := 4;
   Entry_Slot : constant Address := 7;

   Code : constant Program :=
     (Last => 7,
      Code =>
        [Out_To (Pins, 1, Side => Left_Low),
         Jmp (Left_Loop, X_Decrement, Side => Left_High),
         --  The left sample's last bit: LRCLK rises
         Out_To (Pins, 1, Side => Right_Low),
         Set (X, 14, Side => Right_High),
         Out_To (Pins, 1, Side => Right_Low),
         Jmp (Right_Loop, X_Decrement, Side => Right_High),
         --  The right sample's last bit: LRCLK falls
         Out_To (Pins, 1, Side => Left_Low),
         --  Entry: fifteen more bits, then the last
         Set (X, 14, Side => Left_High)],
      Wrap_Target => Left_Loop,
      Wrap => Entry_Slot,
      Side_Bits => 2,
      Side_Optional => False);
end Keel.PIO.I2S_Out_Program;
