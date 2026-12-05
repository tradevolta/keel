--  SPDX-License-Identifier: Apache-2.0
with Keel.UI.Fonts; use Keel.UI.Fonts;

package body Step_Plot is
   use type Interfaces.Unsigned_8;

   --  The plot's rows: 10 (the top) to 53 (zero)
   Plot_Top : constant := 10;
   Plot_Bottom : constant := 53;

   procedure Set (P : in out Pages; X : Column; Y : Natural) is
   begin
      if Y < Height then
         P (Y / 8, X) := P (Y / 8, X) or 2**(Y mod 8);
      end if;
   end Set;

   function Is_Set (P : Pages; X : Column; Y : Natural) return Boolean
   is ((P (Y / 8, X) and 2**(Y mod 8)) /= 0);

   function Image (N : Integer) return String is
      S : constant String := Integer'Image (N);
   begin
      return (if N < 0 then S else S (S'First + 1 .. S'Last));
   end Image;

   --  Tenths of rpm as whole rpm, to the nearest
   function RPM (Deci : Integer) return String is
     (Image ((if Deci >= 0 then (Deci + 5) / 10
              else -((-Deci + 5) / 10))));

   function Header (Target, Speed : Integer) return String is
     ("set " & RPM (Target) & " is " & RPM (Speed));

   function Footer (Milliamps, Duty_Percent : Integer) return String is
      A : constant Natural := abs Milliamps;
      Hundredths : constant Natural := (A + 5) / 10;
      Frac : constant String := Image (Hundredths mod 100);
   begin
      return (if Milliamps < 0 then "-" else "")
        & Image (Hundredths / 100) & "."
        & (if Frac'Length = 1 then "0" & Frac else Frac)
        & "A d " & Image (Duty_Percent) & "%";
   end Footer;

   function Scale_Top (T : Trace) return Positive is
      Most : Natural := 0;
   begin
      for Pt of T loop
         Most := Natural'Max (Most, abs Pt.Target);
         Most := Natural'Max (Most, abs Pt.Speed);
      end loop;
      declare
         Room : constant Natural := Most + Most / 4;
         Step : constant := 500;
      begin
         return Positive'Max (1_000, (Room + Step - 1) / Step * Step);
      end;
   end Scale_Top;

   --  Text on a page, 8 by 8 characters from column 0
   procedure Put (P : in out Pages; Row : Page; S : String) is
      X : Natural := 0;
   begin
      for C of S loop
         exit when X > Width - Glyph_Size;
         declare
            G : constant Glyph := Glyph_Of (C);
            B : Interfaces.Unsigned_8;
         begin
            for Col in Glyph_Index loop
               B := 0;
               for R in Glyph_Index loop
                  if Is_Set (G, R, Col) then
                     B := B or 2**R;
                  end if;
               end loop;
               P (Row, X + Col) := B;
            end loop;
         end;
         X := X + Glyph_Size;
      end loop;
   end Put;

   procedure Draw
     (P : out Pages; T : Trace; Top_Line, Bottom_Line : String)
   is
      Top : constant Positive := Scale_Top (T);
      Span : constant := Plot_Bottom - Plot_Top;

      --  A speed's row; below zero sits on the axis
      function Row (V : Integer) return Natural is
        (Plot_Bottom
         - Natural'Min (Natural'Max (V, 0), Top) * Span / Top);
   begin
      P := [others => [others => 0]];
      Put (P, 0, Top_Line);
      Put (P, 7, Bottom_Line);
      --  The axis, and a tick every 25 samples (250 ms)
      for X in Column loop
         Set (P, X, Plot_Bottom + 1);
         if X mod 25 = 0 then
            Set (P, X, Plot_Bottom + 2);
         end if;
      end loop;
      for I in 0 .. T'Length - 1 loop
         declare
            X : constant Column := I;
            Pt : constant Point := T (T'First + I);
            Now : constant Natural := Row (Pt.Speed);
         begin
            if X mod 2 = 0 then
               Set (P, X, Row (Pt.Target));
            end if;
            Set (P, X, Now);
            --  Join this sample to the last one with a vertical run
            if I > 0 then
               declare
                  Before : constant Natural :=
                    Row (T (T'First + I - 1).Speed);
               begin
                  for Y in Natural'Min (Before, Now) + 1
                         .. Natural'Max (Before, Now) - 1
                  loop
                     Set (P, X, Y);
                  end loop;
               end;
            end if;
         end;
      end loop;
   end Draw;
end Step_Plot;
