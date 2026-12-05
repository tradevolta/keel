Card_Bus : SPI.Device (SPI.SPI1, CS => 17);
TFT_CS : Output_Pin (13);

package Link is new Keel.Bus.SPI.Device_Signature
  (SPI.Device, SPI.Acquire, SPI.Release, SPI.Write, SPI.Exchange,
   SPI.Start_Stream, SPI.Finish_Stream);
package Timer is new Keel.Time.Clock_Signature
  (Keel.Time.Bare.Clock, Keel.Time.Bare.Wait_Until);
package SD is new Keel.FS.SD_SPI
  (Link, SPI.Set_Rate, SPI.Write_Deselected, Timer, Card_Bus);
package Card_Disk is new Keel.FS.Block_Device
  (SD.Card, SD.Read, SD.Write, SD.Blocks);
package FAT is new Keel.FS.FAT (Card_Disk, Wall_Clock.Stamp);
use type FAT.Kind;
