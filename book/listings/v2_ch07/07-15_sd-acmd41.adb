--  ACMD41 (CMD55 first) until the card leaves the idle state,
--  for up to a second; HCS set says SDHC is welcome
Deadline := After (1_000);
loop
   Ask (C, 55, 0, R1, No_Extra, Good);
   exit when not Good or else (R1 and not In_Idle) /= 0;
   Ask (C, 41, (if Version_2 then 16#4000_0000# else 0), R1,
        No_Extra, Good);
   exit when not Good or else R1 /= In_Idle
     or else Timer.Clock >= Deadline;
end loop;
