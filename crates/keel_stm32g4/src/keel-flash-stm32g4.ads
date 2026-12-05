--  SPDX-License-Identifier: Apache-2.0
--  Keel.Flash.STM32G4: pages of bank 2 of the STM32G474's 512 KB
--  flash, in dual-bank mode, as the part leaves the factory (RM0440
--  Rev 9, 3.3). The program runs from bank 1 while bank 2 is erased
--  or programmed, so nothing has to move to RAM (3.3.8).
package Keel.Flash.STM32G4 is
   Page_Size : constant := 2_048;
   Bank_Pages : constant := 128;
   Bank_2 : constant := 16#0804_0000#;

   --  DBANK is set: two banks of 2 KB pages
   function Dual_Bank return Boolean;

   --  The end of the program image, as an offset into flash
   function Image_End return Natural;

   --  Count pages of bank 2 from page First. Not_Supported from
   --  every operation in single-bank mode, or if the pages overlap
   --  the image or run off the bank.
   generic
      First : Natural;
      Count : Positive;
   package Region is
      function Usable return Boolean;
      procedure Read (Offset : Natural; Data : out Byte_Array);
      procedure Program
        (Offset : Natural; Data : Byte_Array; Stat : out Status);
      procedure Erase (S : Natural; Stat : out Status);
      package Signature is new Region_Signature
        (Page_Size, Count, Read, Program, Erase);
   end Region;
end Keel.Flash.STM32G4;
