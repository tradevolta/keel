procedure Next
  (S : in out Setting; Counts : Count; D : out Decision) is
begin
   D := Measure_Again;
   if Counts <= 100 then
      --  Too dark to count well: more gain, then more time
      if S.G < 4 then
         S.G := S.G + 1;
      elsif S.IT < 3 then
         S.IT := S.IT + 1;
      else
         D := Use_It;
      end if;
   elsif Counts > 10_000 and then S.IT > -2 then
      --  Bright: a shorter time. At 25 ms there is none shorter,
      --  so that count is used.
      S.IT := S.IT - 1;
   else
      D := Use_It;
   end if;
end Next;
