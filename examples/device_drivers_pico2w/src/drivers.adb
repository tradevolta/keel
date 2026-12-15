--  SPDX-License-Identifier: Apache-2.0
--  Experimental: an SHT4x, a VEML7700, an INA219 and a 24LC32A on a
--  Pico 2 W's I2C0, all through Keel.Device (the wiring is in Rig and
--  the README). Each second: temperature, humidity, light, the
--  INA219's bus voltage and current on Keel.Trace; at start, a boot
--  count kept in the EEPROM's first byte.
with Keel;
with Keel.Bus.I2C;
with Keel.Bus.I2C.RP2350;
with Keel.Clock.RP2350;      use Keel.Clock.RP2350;
with Keel.GPIO.RP2350;
with Keel.Time;              use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.Device;            use Keel.Device;
with Keel.Device.SHT4x;
with Keel.Device.SHT4x.I2C;
with Keel.Device.VEML7700;
with Keel.Device.VEML7700.I2C;
with Keel.Device.INA219;
with Keel.Device.INA219.I2C;
with Keel.Device.EEPROM_24LC;
with Rig;

procedure Drivers is
   package Humid renames Keel.Device.SHT4x.I2C;
   package Light renames Keel.Device.VEML7700.I2C;
   package Power renames Keel.Device.INA219.I2C;
   use type Keel.Bus.I2C.Byte;

   function Img (V : Long_Long_Integer) return String is
      S : constant String := V'Image;
   begin
      return (if V < 0 then S else S (S'First + 1 .. S'Last));
   end Img;

   Result : Keel.Status;
   Stat : Status;
   Boots : Keel.Bus.I2C.Byte := 0;
   Climate : Keel.Device.SHT4x.Reading;
   Lux : Keel.Device.VEML7700.Reading;
   Done : Boolean;
   MV : Natural := 0;
   UA : Integer := 0;
   Next : Time;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Result);
   Keel.Time.Bare.Start (Crystal);
   Keel.GPIO.RP2350.Enable;

   Keel.Bus.I2C.RP2350.Open
     (Rig.I2C0, SDA => Rig.SDA, SCL => Rig.SCL, Rate => 400_000,
      Result => Result);
   Keel.Trace.Put_Line ("I2C0: " & Result'Image);

   Rig.Humid_Device.Open
     ((Device_Address => Keel.Device.SHT4x.Default_I2C_Address), Stat);
   Humid.Open (Rig.Humid, Stat);
   Keel.Trace.Put_Line ("SHT4x: " & Stat'Image);

   Rig.Light_Device.Open
     ((Device_Address => Keel.Device.VEML7700.Default_I2C_Address),
      Stat);
   Light.Open (Rig.Light, Stat);
   Keel.Trace.Put_Line ("VEML7700: " & Stat'Image);

   --  The usual breakout: a 100 mOhm shunt; 100 uA steps reach 3.2 A
   Rig.Power_Device.Open
     ((Device_Address => Keel.Device.INA219.Default_I2C_Address), Stat);
   Power.Open (Rig.Power, Stat => Stat);
   Power.Set_Calibration (Rig.Power, 100, 100, Stat);
   Keel.Trace.Put_Line ("INA219: " & Stat'Image);

   Rig.Memory_Device.Open
     ((Device_Address => Keel.Device.EEPROM_24LC.Default_I2C_Address),
      Stat);
   Rig.EEPROM.Open (Rig.Memory, Stat);
   if Stat = Ok then
      Rig.EEPROM.Read_Byte (Rig.Memory, 0, Boots, Stat);
      Boots := Boots + 1;
      Rig.EEPROM.Write_Byte (Rig.Memory, 0, Boots, Stat);
   end if;
   Keel.Trace.Put_Line
     ("24LC32A: " & Stat'Image & ", boot" & Boots'Image);

   Next := Keel.Time.Bare.Clock;
   loop
      Humid.Start_Measurement (Rig.Humid, Stat);
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Keel.Device.SHT4x.Measurement_Time);
      Humid.Read_Measurement (Rig.Humid, Climate, Stat);

      loop
         Light.Read_Step (Rig.Light, Lux, Done, Stat);
         exit when Done or else Stat /= Ok;
         Keel.Time.Bare.Wait_Until
           (Keel.Time.Bare.Clock + Light.Wait_Time (Rig.Light));
      end loop;

      Power.Read_Bus_Voltage (Rig.Power, MV, Stat);
      Power.Read_Current (Rig.Power, UA, Stat);

      Keel.Trace.Put_Line
        (Img (Long_Long_Integer (Climate.Temperature)) & " cC, "
         & Img (Long_Long_Integer (Climate.Humidity)) & " c%RH, "
         & Img (Lux.Illuminance) & " mlx, "
         & Img (Long_Long_Integer (MV)) & " mV, "
         & Img (Long_Long_Integer (UA)) & " uA");

      Next := Next + Milliseconds (1_000);
      Keel.Time.Bare.Wait_Until (Next);
   end loop;
end Drivers;
