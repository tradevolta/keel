--  CMD8: 2.7-3.6 V and the check pattern 0xAA. A version 1
--  card calls it illegal.
Ask (C, 8, 16#1AA#, R1, R7, Good);
Version_2 := (R1 and Illegal) = 0;
if not Good
  or else (Version_2
           and then (R1 /= In_Idle or else R7 (2) /= 1
                     or else R7 (3) /= 16#AA#))
then
   C.Response := R1;
   Fail ((if Good then Unusable else Busy_Bus));
   return;
end if;
