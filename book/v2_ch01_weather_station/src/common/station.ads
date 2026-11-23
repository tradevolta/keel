--  SPDX-License-Identifier: Apache-2.0
--  The weather station: the BME280, the SHT40 and the VEML7700 read
--  every two seconds, without waiting in between, and the readings
--  drawn on the OLED. Poll moves things on one step each time round
--  the main loop, so the shell stays quick. A bus that is stuck or
--  times out is recovered at once, and the next cycle carries on.
with Keel.Bus.I2C;
with Keel.Drivers;
with Keel.Drivers.BME280;

package Station is
   Cycle_Ms : constant := 2_000;

   --  Look for the four devices and set them up. The OLED is tried
   --  at 0x3C, then at 0x3D.
   procedure Initialize;

   procedure Poll;

   type Part is (BME280, SHT40, VEML7700, OLED);

   type Part_State is record
      Present : Boolean := False;
      Address : Keel.Bus.I2C.Device_Address := 16#08#;
      Status  : Keel.Drivers.Reading_Status := Keel.Drivers.No_Device;
      Bus     : Keel.Bus.I2C.Status := Keel.Bus.I2C.Ok;
   end record;

   type Readings is record
      Air       : Keel.Drivers.BME280.Reading;
      SHT_C     : Integer := 0;    --  hundredths of a degree
      SHT_RH    : Natural := 0;    --  hundredths of a percent
      Milli_Lux : Long_Long_Integer := 0;
      Counts    : Natural := 0;
      Gain      : Positive := 1;   --  the setting the count used
      IT        : Integer := 0;
      Cycles    : Natural := 0;
      Took_Ms   : Natural := 0;    --  the last cycle, start to end
   end record;

   function State (P : Part) return Part_State;
   function Last return Readings;

   --  Times the station recovered the bus by itself
   function Recoveries return Natural;

   --  Read the sensors again from the start, after "i2c recover"
   procedure Restart;
end Station;
