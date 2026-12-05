F.Connect.all;
F.Exit_XIP.all;
if Erase then
   --  4 KB sector erases, or 64 KB D8h block erases where they
   --  fit (5.4.8.10)
   F.Erase (Addr, Count, 16#1_0000#, 16#D8#);
else
   F.Program (Addr, Data, Count);
end if;
F.Flush.all;  --  also lets go of the chip select
F.Stub.all;
Pad_0 := P0;
Pad_1 := P1;
Pad_2 := P2;
Pad_3 := P3;
Pad_4 := P4;
Pad_5 := P5;
M1_Timing := T;
M1_RFMT := RF;
M1_RCMD := RC;
