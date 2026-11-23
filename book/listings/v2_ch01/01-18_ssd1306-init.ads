--  The start-up sequence: the datasheet's software flow (charge
--  pump note, Figure 2), in the order and with the values
--  Adafruit's library (2.5.17) sends to a 128 x 64 module with
--  the internal charge pump, plus horizontal addressing
Init_Sequence : constant Byte_Array :=
  [16#AE#,           --  display off
   16#D5#, 16#80#,   --  clock divide ratio and oscillator
   16#A8#, 16#3F#,   --  multiplex ratio: 64 rows
   16#D3#, 16#00#,   --  display offset 0
   16#40#,           --  start line 0
   16#8D#, 16#14#,   --  charge pump on
   16#20#, 16#00#,   --  horizontal addressing mode
   16#A1#,           --  column 127 is SEG0
   16#C8#,           --  scan COM63 to COM0
   16#DA#, 16#12#,   --  alternative COM pins (the reset value)
   16#81#, 16#CF#,   --  contrast
   16#D9#, 16#F1#,   --  pre-charge period
   16#DB#, 16#40#,   --  VCOMH deselect level
   16#A4#,           --  show the RAM
   16#A6#,           --  normal, not inverse
   16#AF#];          --  display on
