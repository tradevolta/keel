--  SPDX-License-Identifier: Apache-2.0
package body Dashboard is

   procedure Record_Level (R : in out Readings; Centi : Integer) is
   begin
      R.Past (1 .. History_Length - 1) := R.Past (2 .. History_Length);
      R.Past (History_Length) := Dial_Of (Centi);
      R.Needle := Ease (R.Needle, Dial_Of (Centi));
      R.Level := Centi;
   end Record_Level;

   function dB_Image (Centi : Integer) return String is
      Tenths : constant Natural := (abs Centi + 5) / 10;
      Whole  : constant String := Natural'Image (Tenths / 10);
   begin
      return (if Centi < 0 and then Tenths > 0 then "-" else "")
        & Whole (2 .. Whole'Last) & "."
        & Character'Val (Character'Pos ('0') + Tenths mod 10);
   end dB_Image;

   function MHz_Image (Hz : Natural) return String is
      Whole : constant String := Natural'Image (Hz / 1_000_000);
      Milli : constant String :=
        Natural'Image (1_000 + Hz / 1_000 mod 1_000);
   begin
      return Whole (2 .. Whole'Last) & "." & Milli (3 .. 5) & " MHz";
   end MHz_Image;
end Dashboard;
