--  SPDX-License-Identifier: Apache-2.0
--  List every device that answers on I2C0 (SDA GP4, SCL GP5) at
--  400 kHz, then read one register. STEMMA QT / Qwiic breakouts
--  bring their own pull-up resistors; bare chips need 4.7 kohm ones.
with Interfaces;
with Keel;                use type Keel.Status;
with Keel.Bus.I2C;        use Keel.Bus.I2C;
with Keel.Bus.I2C.Registers;
with Keel.Bus.I2C.RP2350; use Keel.Bus.I2C.RP2350;
with Keel.Clock.RP2350;
with Keel.GPIO.RP2350;
with Keel.Time.Bare;
with Keel.Trace;

procedure I2C_Scan is
   --  Any controller that fits the signature works with the generic
   --  register helpers and with every I2C driver
   package Port is new Controller_Signature
     (Controller, Keel.Bus.I2C.RP2350.Write, Keel.Bus.I2C.RP2350.Read,
      Keel.Bus.I2C.RP2350.Write_Read);
   package Regs is new Keel.Bus.I2C.Registers (Port);

   Bus    : Controller (I2C0);
   Result : Keel.Status;
   Stat   : Keel.Bus.I2C.Status;
   Found  : Regs.Presence;
   Count  : Natural;
   Id     : Byte;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Result);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;

   Open (Bus, SDA => 4, SCL => 5, Rate => 400_000, Result => Result);
   Keel.Trace.Put_Line ("I2C0: " & Result'Image);

   Regs.Scan (Bus, Found, Count, Stat);
   Keel.Trace.Put_Line ("scan: " & Stat'Image & "," & Count'Image
                        & " devices");
   for A in Found'Range loop
      if Found (A) then
         Keel.Trace.Put ("  ");
         Keel.Trace.Put_Hex (Interfaces.Unsigned_32 (A));
         Keel.Trace.Put_Line ("");
      end if;
   end loop;

   --  A BME280 at 0x77 has its chip id, 0x60, in register 0xD0
   Regs.Read_8 (Bus, 16#77#, 16#D0#, Id, Stat);
   Keel.Trace.Put_Line ("0x77 register 0xD0: " & Stat'Image & Id'Image);
   loop
      null;
   end loop;
end I2C_Scan;
