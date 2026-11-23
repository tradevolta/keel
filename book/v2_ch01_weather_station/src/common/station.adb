--  SPDX-License-Identifier: Apache-2.0
with Board;
with Interfaces;                use type Interfaces.Unsigned_8;
with Console_Log;               use Console_Log;
with Keel.Bus.I2C;              use Keel.Bus.I2C;
with Keel.Drivers;              use Keel.Drivers;
with Keel.Drivers.BME280.I2C;
with Keel.Drivers.SHT4x;
with Keel.Drivers.SSD1306;
with Keel.Drivers.VEML7700;     use Keel.Drivers.VEML7700;
with Keel.Drivers.VEML7700.I2C;
with Keel.UI.Fonts;             use Keel.UI.Fonts;
with Sensor_Bus;                use Sensor_Bus;
with Text;                      use Text;

package body Station is
   package BME is new Keel.Drivers.BME280.I2C (Sensor_Bus.Signature);
   package SHT is new Keel.Drivers.SHT4x (Sensor_Bus.Signature);
   package Light is
     new Keel.Drivers.VEML7700.I2C (Sensor_Bus.Signature);
   package Screen is new Keel.Drivers.SSD1306 (Sensor_Bus.Signature);

   Air   : BME.Device;
   Humid : SHT.Device;
   Lux   : Light.Device;
   Panel : Screen.Device;
   Frame : Screen.Frame;

   Parts : array (Part) of Part_State;
   Now   : Readings;
   Fixes : Natural := 0;

   --  Where the cycle is: Waiting for the next one, Converting
   --  while the BME280 and the SHT40 measure, Lighting while the
   --  VEML7700 integrates
   type Phase is (Waiting, Converting, Lighting);
   At_Phase : Phase := Waiting;
   Began    : Natural := 0;   --  the cycle's start, uptime ms
   Due      : Natural := 0;   --  when the phase's wait is over

   function State (P : Part) return Part_State is (Parts (P));
   function Last return Readings is (Now);
   function Recoveries return Natural is (Fixes);

   type Address_List is array (Positive range <>) of Device_Address;

   --  Times are uptime milliseconds, which wrap after 24.8 days, so
   --  they are compared by their difference modulo the wrap: Since
   --  is how long ago T was, Reached whether T is now or past (less
   --  than half a wrap ago), and Later the time Ms from now
   Wrap : constant Long_Long_Integer :=
     Long_Long_Integer (Natural'Last) + 1;

   function Since (T : Natural) return Natural is
     (Natural ((Long_Long_Integer (Board.Uptime_Ms)
                - Long_Long_Integer (T)) mod Wrap));
   function Reached (T : Natural) return Boolean is
     (Long_Long_Integer (Since (T)) < Wrap / 2);
   function Later (Ms : Natural) return Natural is
     (Natural ((Long_Long_Integer (Board.Uptime_Ms)
                + Long_Long_Integer (Ms)) mod Wrap));

   --  The end of a cycle: count it, draw, wait for the next
   procedure Finish;

   procedure Note (P : Part; S : Reading_Status; B : Status) is
   begin
      Parts (P).Status := S;
      Parts (P).Bus := B;
   end Note;

   --  A failure of the bus itself, rather than of one device: clear
   --  it now, so the next cycle has a bus to work with
   procedure Check_Bus (B : Status) is
      Result : Clear_Result;
      Clocks : Natural;
   begin
      if B in Bus_Stuck | Timeout then
         Recover (Result, Clocks);
         Fixes := Fixes + 1;
         Log.Warn ("i2c: " & Lower (B'Image) & ", bus clear: "
                      & Lower (Result'Image) & " after "
                      & Image (Clocks) & " clocks");
      end if;
   end Check_Bus;

   --  The OLED: 16 characters of 8 by 8 pixels on each of 8 pages

   procedure Put (Line : Screen.Page; S : String) is
      X : Natural := 0;
   begin
      for C of S loop
         exit when X > Screen.Width - Glyph_Size;
         declare
            G : constant Glyph := Glyph_Of (C);
         begin
            for Col in Glyph_Index loop
               declare
                  B : Keel.Bus.I2C.Byte := 0;
               begin
                  for Row in Glyph_Index loop
                     if Is_Set (G, Row, Col) then
                        B := B + 2**Row;
                     end if;
                  end loop;
                  Frame (Line, X + Col) := B;
               end;
            end loop;
         end;
         X := X + Glyph_Size;
      end loop;
   end Put;

   procedure Draw is
      Stat : Reading_Status;
   begin
      if not Parts (OLED).Present then
         return;
      end if;
      Screen.Clear (Frame);
      Put (0, "Desk weather v1");
      if Parts (BME280).Status = Ok then
         Put (2, Fixed (Now.Air.Centi_C, 2) & " C "
                 & Fixed (Now.Air.Centi_RH, 1, 2) & " %");
         Put (3, Fixed (Now.Air.Pascals, 2) & " hPa");
      else
         Put (2, "bme280 --");
      end if;
      if Parts (SHT40).Status = Ok then
         Put (5, Fixed (Now.SHT_C, 2) & " C "
                 & Fixed (Now.SHT_RH, 1, 2) & " %");
      else
         Put (5, "sht40 --");
      end if;
      if Parts (VEML7700).Status = Ok then
         Put (7, Fixed (Integer (Now.Milli_Lux / 100), 1) & " lx");
      else
         Put (7, "veml7700 --");
      end if;
      Screen.Flush (Panel, Port, Frame, Stat);
      Note (OLED, Stat, Screen.Last_Bus_Status (Panel));
      Check_Bus (Parts (OLED).Bus);
   end Draw;

   procedure Initialize is
      Stat : Reading_Status;
   begin
      Parts (BME280).Address := Keel.Drivers.BME280.Default_Address;
      Parts (SHT40).Address := SHT.Default_Address;
      Parts (VEML7700).Address := Default_Address;

      BME.Initialize (Air, Port, Stat);
      Note (BME280, Stat, BME.Last_Bus_Status (Air));
      Check_Bus (Parts (BME280).Bus);

      --  The SHT40 has no identity register: a serial number with a
      --  good CRC is the proof it is there
      declare
         Serial : Interfaces.Unsigned_32;
      begin
         SHT.Serial_Number (Humid, Port, Serial, Stat);
         Note (SHT40, Stat, SHT.Last_Bus_Status (Humid));
         Check_Bus (Parts (SHT40).Bus);
      end;

      Light.Initialize (Lux, Port, Stat);
      Note (VEML7700, Stat, Light.Last_Bus_Status (Lux));
      Check_Bus (Parts (VEML7700).Bus);

      for A of Address_List'(Screen.Address_SA0_Low,
                              Screen.Address_SA0_High)
      loop
         Screen.Initialize (Panel, Port, Stat, A);
         Note (OLED, Stat, Screen.Last_Bus_Status (Panel));
         Parts (OLED).Address := A;
         exit when Stat = Ok;
      end loop;
      Check_Bus (Parts (OLED).Bus);

      for P in Part loop
         Parts (P).Present := Parts (P).Status = Ok;
         if Parts (P).Present then
            Log.Info (Lower (P'Image) & " at "
                      & Hex (Natural (Parts (P).Address)));
         else
            Log.Warn (Lower (P'Image) & ": "
                         & Lower (Parts (P).Status'Image));
         end if;
      end loop;
      Restart;
   end Initialize;

   procedure Restart is
   begin
      At_Phase := Waiting;
      Due := Board.Uptime_Ms;
   end Restart;

   procedure Start_Cycle is
      Stat : Reading_Status;
   begin
      Began := Board.Uptime_Ms;
      if Parts (BME280).Present then
         if not BME.Ready (Air) then
            BME.Initialize (Air, Port, Stat);
            Note (BME280, Stat, BME.Last_Bus_Status (Air));
         end if;
         if BME.Ready (Air) then
            BME.Start (Air, Port, Stat);
            Note (BME280, Stat, BME.Last_Bus_Status (Air));
         end if;
         Check_Bus (Parts (BME280).Bus);
      end if;
      if Parts (SHT40).Present then
         SHT.Start (Humid, Port, Stat);
         Note (SHT40, Stat, SHT.Last_Bus_Status (Humid));
         Check_Bus (Parts (SHT40).Bus);
      end if;
      --  The longer of the two: the BME280's 9.3 ms, plus a
      --  millisecond, as the uptime counts whole ones
      Due := Later (11);
      At_Phase := Converting;
   end Start_Cycle;

   procedure Collect is
      Stat : Reading_Status;
   begin
      if Parts (BME280).Present and then BME.Ready (Air) then
         BME.Collect (Air, Port, Now.Air, Stat);
         Note (BME280, Stat, BME.Last_Bus_Status (Air));
         Check_Bus (Parts (BME280).Bus);
      end if;
      if Parts (SHT40).Present then
         declare
            T  : SHT.Centi_Celsius;
            RH : SHT.Centi_Percent;
         begin
            SHT.Collect (Humid, Port, T, RH, Stat);
            Note (SHT40, Stat, SHT.Last_Bus_Status (Humid));
            if Stat = Ok then
               Now.SHT_C := T;
               Now.SHT_RH := RH;
            end if;
            Check_Bus (Parts (SHT40).Bus);
         end;
      end if;
      if Parts (VEML7700).Present then
         Due := Later (Light.Wait_Us (Lux) / 1_000 + 1);
         At_Phase := Lighting;
      else
         Finish;
      end if;
   end Collect;

   procedure Finish is
   begin
      Now.Cycles := Now.Cycles + 1;
      Now.Took_Ms := Since (Began);
      Draw;
      Due := Later (Cycle_Ms - Now.Took_Ms mod Cycle_Ms);
      At_Phase := Waiting;
   end Finish;

   procedure Step_Light is
      Taken  : constant Setting := Light.Current (Lux);
      ML     : Milli_Lux;
      Counts : Count;
      Done   : Boolean;
      Stat   : Reading_Status;
   begin
      Light.Step (Lux, Port, ML, Counts, Done, Stat);
      Note (VEML7700, Stat, Light.Last_Bus_Status (Lux));
      Check_Bus (Parts (VEML7700).Bus);
      if Done then
         if Stat = Ok then
            Now.Milli_Lux := Long_Long_Integer (ML);
            Now.Counts := Counts;
            Now.Gain := Taken.G;
            Now.IT := Taken.IT;
         end if;
         Finish;
      else
         Due := Later (Light.Wait_Us (Lux) / 1_000 + 1);
      end if;
   end Step_Light;

   procedure Poll is
   begin
      if not Reached (Due) then
         return;
      end if;
      case At_Phase is
         when Waiting    => Start_Cycle;
         when Converting => Collect;
         when Lighting   => Step_Light;
      end case;
   end Poll;
end Station;
