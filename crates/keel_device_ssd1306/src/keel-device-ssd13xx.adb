--  SPDX-License-Identifier: Apache-2.0
with Keel.UI.Fonts;

package body Keel.Device.Ssd13xx
  with SPARK_Mode
is
   procedure Clear (F : out Frame_Buffer) is
   begin
      F := [others => 0];
   end Clear;

   procedure Draw_Pixel
     (F : in out Frame_Buffer; X, Y : Coordinate; On : Boolean := True)
   is
   begin
      if X in Column and then Y in Row then
         if On then
            F (Index (X, Y)) := F (Index (X, Y)) or Bit (Y);
         else
            F (Index (X, Y)) := F (Index (X, Y)) and not Bit (Y);
         end if;
      end if;
   end Draw_Pixel;

   procedure Draw_Horizontal_Line
     (F : in out Frame_Buffer; X, Y : Coordinate; Length : Natural;
      On : Boolean := True) is
   begin
      for I in 0 .. Natural'Min (Length, Width + 1) - 1 loop
         exit when X + I > Coordinate'Last;
         Draw_Pixel (F, X + I, Y, On);
      end loop;
   end Draw_Horizontal_Line;

   procedure Draw_Vertical_Line
     (F : in out Frame_Buffer; X, Y : Coordinate; Length : Natural;
      On : Boolean := True) is
   begin
      for I in 0 .. Natural'Min (Length, Height + 1) - 1 loop
         exit when Y + I > Coordinate'Last;
         Draw_Pixel (F, X, Y + I, On);
      end loop;
   end Draw_Vertical_Line;

   procedure Draw_Char
     (F : in out Frame_Buffer; X, Y : Coordinate; C : Character;
      On : Boolean := True)
   is
      use Keel.UI.Fonts;
      G : constant Glyph := Glyph_Of (C);
   begin
      for R in Glyph_Index loop
         for K in Glyph_Index loop
            if Is_Set (G, R, K)
              and then X + K <= Coordinate'Last
              and then Y + R <= Coordinate'Last
            then
               Draw_Pixel (F, X + K, Y + R, On);
            end if;
         end loop;
      end loop;
   end Draw_Char;

   procedure Draw_String
     (F : in out Frame_Buffer; X, Y : Coordinate; S : String;
      On : Boolean := True)
   is
      Cx : Coordinate := X;
   begin
      for C of S loop
         exit when Cx >= Width;
         pragma Loop_Invariant (Cx < Width);
         Draw_Char (F, Cx, Y, C, On);
         Cx := Cx + Char_Width;
      end loop;
   end Draw_String;
end Keel.Device.Ssd13xx;
