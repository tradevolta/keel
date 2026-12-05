--  SPDX-License-Identifier: Apache-2.0
package body Keel.Encoder
  with SPARK_Mode
is
   function Moved (Old, Now : Count) return Movement is
      D : constant Count := Now - Old;
   begin
      if D < 2**31 then
         pragma Assert (Long_Long_Integer (D) mod 2**32
                        = Long_Long_Integer (D));
         return Movement (D);
      else
         pragma Assert ((Long_Long_Integer (D) - 2**32) mod 2**32
                        = Long_Long_Integer (D));
         return Movement (Long_Long_Integer (D) - 2**32);
      end if;
   end Moved;

   function Start (Length : Window_Length; Now : Count) return Window
   is ((Length => Length, Seen => [others => Now], Next => 1,
        Last => Now));

   procedure Push (W : in out Window; Now : Count; Over : out Movement)
   is
   begin
      Over := Moved (W.Seen (W.Next), Now);
      W.Seen (W.Next) := Now;
      W.Next := (if W.Next = W.Length then 1 else W.Next + 1);
      W.Last := Now;
   end Push;
end Keel.Encoder;
