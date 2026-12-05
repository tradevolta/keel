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
