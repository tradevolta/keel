--  SPDX-License-Identifier: Apache-2.0
--  Read a SPI NOR flash chip's JEDEC id on SPI1: D13 (PA5, SCK), D12
--  (PA6, MISO), D11 (PA7, MOSI), chip select on D10 (PB6). Note that
--  LD2 shares PA5 with SCK.
with Keel;                use type Keel.Status;
with Keel.Bus.SPI;        use Keel.Bus.SPI;
with Keel.Bus.SPI.STM32G4;
with Keel.Clock;
with Keel.GPIO.STM32G4;
with Keel.Clock.STM32G4;  use Keel.Clock.STM32G4;
with Keel.Time.Bare;
with Keel.Trace;

procedure Nucleo_SPI is
   package SPI renames Keel.Bus.SPI.STM32G4;

   Flash : SPI.Device (SPI.SPI1, CS_Port => Keel.GPIO.STM32G4.B, CS_Pin => 6);
   Stat  : Keel.Status;
   Setup : Keel.Clock.PLL_Config;
   Found : Boolean;
   Data  : Byte_Array (0 .. 3) := [16#9F#, 0, 0, 0];
begin
   Keel.Trace.Initialize;
   Keel.Clock.Solve (PLL, HSI16, 150_000_000, False, Setup, Found);
   if Found then
      Run_From_PLL (Setup, Stat);
   end if;
   Keel.Time.Bare.Start (Sys_Frequency);

   SPI.Open (SPI.SPI1, Stat);
   SPI.Attach (Flash, (Mode => 0, Max_Rate => 1_000_000), Stat);
   Keel.Trace.Put_Line ("SPI1: " & Stat'Image & ","
                        & SPI.Rate_Of (Flash)'Image & " Hz");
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
end Nucleo_SPI;
