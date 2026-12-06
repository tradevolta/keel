--  SPDX-License-Identifier: Apache-2.0
--  Write a few bytes to a 24LC32 I2C EEPROM (4 KB, 32-byte pages;
--  Adafruit 5146) on I2C0 (SDA GP4, SCL GP5) and read them back. The
--  driver splits writes at page edges and waits out each write cycle.
with Keel;                 use type Keel.Status;
with Keel.Bus.I2C;         use Keel.Bus.I2C;
with Keel.Bus.I2C.RP2350;  use Keel.Bus.I2C.RP2350;
with Keel.Clock.RP2350;
with Keel.Drivers.EEPROM_24LC;
with Keel.GPIO.RP2350;
with Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure EEPROM_24LC is
   package Port is new Controller_Signature
     (Controller, Keel.Bus.I2C.RP2350.Write, Keel.Bus.I2C.RP2350.Read,
      Keel.Bus.I2C.RP2350.Write_Read);
   package Timer is new Keel.Time.Clock_Signature
     (Keel.Time.Bare.Clock, Keel.Time.Bare.Wait_Until);
   package ROM is new Keel.Drivers.EEPROM_24LC
     (Port, Timer, Size => 4_096, Page => 32);

   Bus    : Controller (I2C0);
   Result : Keel.Status;
   Stat   : Keel.Bus.I2C.Status;
   Data   : constant Byte_Array := [16#4B#, 16#45#, 16#45#, 16#4C#, 1, 2, 3];
   Back   : Byte_Array (Data'Range);
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Result);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;
   Open (Bus, SDA => 4, SCL => 5, Rate => 400_000, Result => Result);

   --  Offset 30: the write crosses a page edge, at 32
   ROM.Write (Bus, Offset => 30, Data => Data, Stat => Stat);
   Keel.Trace.Put_Line ("write: " & Stat'Image);
   ROM.Read (Bus, Offset => 30, Data => Back, Stat => Stat);
   Keel.Trace.Put_Line ("read: " & Stat'Image & ", "
                        & (if Back = Data then "same" else "different"));
   loop
      null;
   end loop;
end EEPROM_24LC;
