--  SPDX-License-Identifier: Apache-2.0
with Ada.Text_IO; use Ada.Text_IO;

package body Report is
   Failed : Natural := 0;

   procedure Say (Line : String) is
   begin
      Put_Line (Line);
   end Say;

   procedure Check (Cond : Boolean; What : String) is
   begin
      if Cond then
         Put_Line ("ok: " & What);
      else
         Put_Line ("FAILED: " & What);
         Failed := Failed + 1;
      end if;
   end Check;

   function Failures return Natural is (Failed);

   function Img (N : Long_Long_Integer) return String is
      S : constant String := N'Image;
   begin
      return (if N < 0 then S else S (S'First + 1 .. S'Last));
   end Img;

   function Hex (N : Long_Long_Integer; Digits_Wanted : Positive := 2)
     return String
   is
      H : constant String := "0123456789ABCDEF";
      R : String (1 .. Digits_Wanted);
      V : Long_Long_Integer := N;
   begin
      for I in reverse R'Range loop
         R (I) := H (Integer (V mod 16) + 1);
         V := V / 16;
      end loop;
      return R;
   end Hex;
end Report;
