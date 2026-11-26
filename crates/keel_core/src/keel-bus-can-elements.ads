--  SPDX-License-Identifier: Apache-2.0
--  Keel.Bus.CAN.Elements: a classic CAN frame as the FDCAN keeps it
--  in its message RAM (RM0440 Rev 9, 44.3.8 and 44.3.9). The first
--  word holds XTD (bit 30), RTR (bit 29) and the identifier, a
--  standard one in bits 28 to 18; the second the DLC in bits 19 to
--  16; the third and fourth data bytes 0 to 7, byte 0 lowest. Here,
--  apart from the hardware, so the host tests and the prover see it.
with Interfaces;

package Keel.Bus.CAN.Elements
  with Pure, SPARK_Mode
is
   use type Interfaces.Unsigned_32;
   subtype Word is Interfaces.Unsigned_32;

   --  The four words of an element that a classic frame uses; the
   --  FDCAN's elements are 18 words, room for 64 bytes of CAN FD
   type Element is array (0 .. 3) of Word;

   XTD : constant Word := 2**30;
   RTR : constant Word := 2**29;

   --  The first word: the format, RTR and the identifier
   function Header (Id : Identifier; Remote : Boolean) return Word is
     ((case Id.Kind is
          when Standard_Format => Word (Id.Base) * 2**18,
          when Extended_Format => XTD or Word (Id.Full))
      or (if Remote then RTR else 0));

   --  The identifier in a first word, from XTD
   function Id_Of (W : Word) return Identifier is
     (if (W and XTD) /= 0
      then Ext (Extended_Id (W and (2**29 - 1)))
      else Std (Standard_Id ((W / 2**18) and (2**11 - 1))));

   procedure Header_Round_Trip (Id : Identifier; Remote : Boolean)
     with Ghost, Global => null,
          Post => Id_Of (Header (Id, Remote)) = Id
                  and then ((Header (Id, Remote) and RTR) /= 0) = Remote;

   --  A Tx buffer element for F: no event stored, classic format
   function To_Tx (F : Frame) return Element;

   --  The frame in an Rx FIFO element. A classic frame's DLC of 9 to
   --  15 means 8 bytes (Table 412); data past the length, and all of
   --  a remote frame's, comes back as 0.
   function From_Rx (E : Element) return Frame
     with Post => Clean (From_Rx'Result);
end Keel.Bus.CAN.Elements;
