--  SPDX-License-Identifier: Apache-2.0
--  Find every DS18B20 on a 1-Wire bus on GP22 (4.7 kohm pull-up to
--  3V3) and read their temperatures once every two seconds. The bus
--  runs in PIO0's state machine 0.
with Keel;                  use type Keel.Status;
with Keel.Clock.RP2350;     use Keel.Clock.RP2350;
with Keel.Drivers.DS18B20;
with Keel.GPIO.RP2350;
with Keel.OneWire;          use Keel.OneWire;
with Keel.OneWire.Protocol;
with Keel.OneWire.RP2350;
with Keel.PIO.RP2350;
with Keel.Time;             use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.Units;

procedure OneWire_DS18B20 is
   package Wire_Bus renames Keel.OneWire.RP2350;
   package Wire is new Bus_Signature
     (Wire_Bus.Bus, Wire_Bus.Reset, Wire_Bus.Touch);
   package Proto is new Keel.OneWire.Protocol (Wire);
   package Probe is new Keel.Drivers.DS18B20 (Wire);

   Bus    : Wire_Bus.Bus (B => 0, M => 0, Pin => 22);
   Found  : array (1 .. 4) of ROM_Code;
   Count  : Natural := 0;
   Search : Proto.Search_State := Proto.Fresh_Search;
   ROM    : ROM_Code;
   More   : Boolean;
   Raw    : Probe.Raw_Temperature;
   Stat   : Keel.Status;
   WStat  : Keel.OneWire.Status;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Stat);
   Keel.Time.Bare.Start (Crystal);
   Keel.GPIO.RP2350.Enable;
   Keel.PIO.RP2350.Enable (0);
   Wire_Bus.Open (Bus, Positive (Sys_Frequency), Stat);
   Keel.Trace.Put_Line ("1-Wire on GP22: " & Stat'Image);

   loop   --  the ROM search: one device each time round
      Proto.Next (Bus, Search, ROM, More, WStat);
      exit when not More or else Count = Found'Last;
      if Family (ROM) = Probe.Family_Code then
         Count := Count + 1;
         Found (Count) := ROM;
      end if;
   end loop;
   Keel.Trace.Put_Line ("DS18B20s found:" & Count'Image);

   loop
      Probe.Start_Conversion (Bus, WStat);   --  all of them at once
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Probe.Conversion_Time);
      for I in 1 .. Count loop
         Probe.Read (Bus, Found (I), Raw, WStat);
         if WStat = Keel.OneWire.Ok and then Raw in Probe.Rated then
            Keel.Trace.Put_Line
              ("probe" & I'Image & ": "
               & Keel.Units.Celsius'Image (Probe.To_Celsius (Raw)) & " C");
         else
            Keel.Trace.Put_Line ("probe" & I'Image & ": " & WStat'Image);
         end if;
      end loop;
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Milliseconds (1_250));
   end loop;
end OneWire_DS18B20;
