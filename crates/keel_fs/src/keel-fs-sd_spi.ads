--  SPDX-License-Identifier: Apache-2.0
--  Keel.FS.SD_SPI: an SD card in SPI mode as a block device. Init
--  wakes the card at 400 kHz, finds SDSC or SDHC/SDXC, turns CRCs on
--  and reads the size; Read and Write move 512-byte blocks.
with Keel.Bus.SPI;
with Keel.Time;

generic
   with package Link is new Keel.Bus.SPI.Device_Signature (<>);
   --  The bus's own operations beyond the signature: the HALs'
   --  Set_Rate and Write_Deselected
   with procedure Set_Rate
     (D : in out Link.Device; Max : Keel.Bus.SPI.Bit_Rate;
      Stat : out Status);
   with procedure Write_Deselected
     (D : in out Link.Device; Data : Keel.Bus.SPI.Byte_Array;
      Stat : out Status);
   with package Timer is new Keel.Time.Clock_Signature (<>);
   --  The card's chip select and its place on the bus
   Bus : in out Link.Device;
   --  The data clock after Init; 25 MHz is the most at default
   --  speed, which is all Init asks the card for
   Fast : Keel.Bus.SPI.Bit_Rate := 12_500_000;
package Keel.FS.SD_SPI is
   --  SDSC addresses bytes; SDHC and SDXC (SDHC here) address blocks
   type Card_Kind is (None, SDSC_V1, SDSC_V2, SDHC);

   --  Why the last operation failed.
   --  No_Card: CMD0 never got an answer. Unusable: the card refused
   --  3.3 V or the check pattern. Slow_Clock: the bus can't go down
   --  to 400 kHz. Busy_Bus: another device held it. Bad_CRC: a block
   --  failed its CRC-16 three times. Refused: an R1 with an error
   --  bit, or a data error token, or a rejected write.
   type Error is
     (None, No_Card, Unusable, Slow_Clock, Busy_Bus, Timeout,
      Bad_CRC, Refused);

   type Card is limited private;

   --  Card, Read, Write and Blocks are what Keel.FS.Block_Device
   --  asks for, so a board instantiates it with them
   procedure Init (C : in out Card; Stat : out Status);

   function Kind (C : Card) return Card_Kind;
   function Last_Error (C : Card) return Error;
   --  The last R1, or data token or response, that wasn't clean
   function Last_Response (C : Card) return Byte;
   --  Blocks read again after a bad CRC-16, since Init
   function Retries (C : Card) return Natural;

   function Blocks (C : Card) return Block_Number;

   procedure Read
     (C : in out Card; N : Block_Number; Data : out Block;
      Stat : out Status);

   procedure Write
     (C : in out Card; N : Block_Number; Data : Block;
      Stat : out Status);

private
   type Card is limited record
      Kind : Card_Kind := None;
      Blocks : Block_Number := 0;
      Last : Error := None;
      Response : Byte := 16#FF#;
      Retries : Natural := 0;
   end record;

   function Kind (C : Card) return Card_Kind is (C.Kind);
   function Last_Error (C : Card) return Error is (C.Last);
   function Last_Response (C : Card) return Byte is (C.Response);
   function Retries (C : Card) return Natural is (C.Retries);
   function Blocks (C : Card) return Block_Number is (C.Blocks);
end Keel.FS.SD_SPI;
