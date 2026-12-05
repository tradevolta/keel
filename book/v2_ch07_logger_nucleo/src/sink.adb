--  SPDX-License-Identifier: Apache-2.0
--  The NUCLEO's sink: the console. Its SPI1 runs from the 150 MHz
--  PCLK2 and divides by 256 at most, 586 kHz, too fast for an SD
--  card's 400 kHz start-up, so each line is printed instead.
with Console_Shell;

package body Sink is
   Count : Natural := 0;

   procedure Open (Stat : out Keel.Status) is
   begin
      Stat := Keel.Ok;
   end Open;

   function Ready return Boolean is (True);

   procedure Append (Name, Header, Line : String; Good : out Boolean)
   is
      pragma Unreferenced (Header);
   begin
      Console_Shell.Put_Line ("csv " & Name & " " & Line);
      Count := Count + 1;
      Good := True;
   end Append;

   function Name return String is ("console (no SD card)");

   function Describe return String is
     ("lines go to the console: SPI1 can't clock below 586 kHz");

   procedure List is
   begin
      Console_Shell.Put_Line ("no card on this board");
   end List;

   procedure Show (File_Name : String) is
      pragma Unreferenced (File_Name);
   begin
      Console_Shell.Put_Line ("no card on this board");
   end Show;

   function Failures return Natural is (0);
end Sink;
