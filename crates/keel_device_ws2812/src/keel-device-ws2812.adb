--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.WS2812
  with SPARK_Mode
is
   procedure Set_Pixel (I : in out Image; Index : Positive; C : Colour)
   is
   begin
      I.Pixels (Index) := C;
   end Set_Pixel;

   procedure Clear (I : in out Image; C : Colour := Colours.Black) is
   begin
      for J in 1 .. I.Count loop
         I.Pixels (J) := C;
         pragma Loop_Invariant
           (for all K in 1 .. J => I.Pixels (K) = C);
         pragma Loop_Invariant (I.Brightness = I.Brightness'Loop_Entry);
      end loop;
   end Clear;

   procedure Set_Brightness (I : in out Image; Level : Intensity) is
   begin
      I.Brightness := Level;
   end Set_Brightness;

   procedure Encode (I : Image; Data : out Byte_Array) is
   begin
      Data := [others => 0];
      for P in 1 .. I.Count loop
         declare
            D : constant Colour :=
              Colours.Dimmed (I.Pixels (P), I.Brightness);
         begin
            Data (3 * P - 2) := D.Green;
            Data (3 * P - 1) := D.Red;
            Data (3 * P) := D.Blue;
         end;
         pragma Loop_Invariant
           (for all Q in 1 .. P =>
              Data (3 * Q - 2)
                = Colours.Dimmed (I.Pixels (Q), I.Brightness).Green
              and then Data (3 * Q - 1)
                = Colours.Dimmed (I.Pixels (Q), I.Brightness).Red
              and then Data (3 * Q)
                = Colours.Dimmed (I.Pixels (Q), I.Brightness).Blue);
      end loop;
   end Encode;
end Keel.Device.WS2812;
