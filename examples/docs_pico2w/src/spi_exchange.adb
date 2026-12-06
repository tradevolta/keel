--  SPDX-License-Identifier: Apache-2.0
--  Read the JEDEC id of a SPI NOR flash chip (a W25Q-series breakout,
--  say) on SPI0: SCK GP18, MOSI (TX) GP19, MISO (RX) GP16, chip
--  select GP17. Command 0x9F, then three bytes back: maker, type,
--  capacity.
with Keel;                use type Keel.Status;
with Keel.Bus.SPI;        use Keel.Bus.SPI;
with Keel.Bus.SPI.RP2350;
with Keel.Clock.RP2350;
with Keel.GPIO.RP2350;
with Keel.Time.Bare;
with Keel.Trace;

procedure SPI_Exchange is
   package SPI renames Keel.Bus.SPI.RP2350;

   Flash : SPI.Device (SPI.SPI0, CS => 17);
   Stat  : Keel.Status;
   Data  : Byte_Array (0 .. 3) := [16#9F#, 0, 0, 0];
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;

   SPI.Open (SPI.SPI0, SCK => 18, TX => 19, RX => 16, Stat => Stat);
   Keel.Trace.Put_Line ("SPI0: " & Stat'Image);
   --  Mode 0, at most 1 MHz: the divider is found for it
   SPI.Attach (Flash, (Mode => 0, Max_Rate => 1_000_000), Stat);
   Keel.Trace.Put_Line ("attach: " & Stat'Image & ","
                        & SPI.Rate_Of (Flash)'Image & " Hz");

   --  Acquire lowers CS and sets the bus up for this device; Exchange
   --  sends Data and replaces each byte with the one that came back
   SPI.Acquire (Flash, Stat);
   if Stat = Keel.Ok then
      SPI.Exchange (Flash, Data);
      SPI.Release (Flash);
   end if;
   Keel.Trace.Put_Line ("JEDEC id:" & Data (1)'Image & Data (2)'Image
                        & Data (3)'Image);
   loop
      null;
   end loop;
end SPI_Exchange;
