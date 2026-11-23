--  SPDX-License-Identifier: Apache-2.0
--  Keel.Drivers.VEML7700.I2C: the VEML7700 on an I2C bus. Initialize
--  powers it on at the first setting. Each Step reads a count and
--  either gives the light or changes the setting and asks to be
--  called again after Wait_Us; the application does the waiting.
generic
   with package Bus is new Keel.Bus.I2C.Controller_Signature (<>);
package Keel.Drivers.VEML7700.I2C
  with SPARK_Mode
is
   --  At most this many settings for one reading: the search could
   --  otherwise go back and forth while the light changes
   Max_Steps : constant := 12;

   type Device is limited private;

   function Last_Bus_Status (Dev : Device) return Keel.Bus.I2C.Status;
   function Current (Dev : Device) return Setting;

   --  How long to wait before the next Step: the integration time
   --  and the 2.5 ms the sensor needs after it is powered on
   --  (application note, Fig. 23)
   function Wait_Us (Dev : Device) return Positive is
     (Integration_Ms (Current (Dev).IT) * 1_000 + 2_500);

   --  Check the device id and power the sensor on at First
   --  Dev is in out: it is a limited private object that lives
   --  across calls. Initialize sets every field, so GNATprove notes
   --  that it reads none.
   pragma Warnings
     (GNATprove, Off, "unused initial value of ""Dev""");
   procedure Initialize
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      Stat : out Reading_Status;
      Addr : Device_Address := Default_Address);
   pragma Warnings
     (GNATprove, On, "unused initial value of ""Dev""");

   --  Read the count at the current setting. Done: Lux is the light
   --  and the sensor is back at First for the next reading. Not
   --  done: the setting changed; call again after Wait_Us.
   procedure Step
     (Dev    : in out Device;
      Port   : in out Bus.Controller;
      Lux    : out Milli_Lux;
      Counts : out Count;
      Done   : out Boolean;
      Stat   : out Reading_Status)
     with Post => (if Stat /= Ok then Done and then Lux = 0);
private
   type Device is limited record
      Addr  : Device_Address := Default_Address;
      Now   : Setting := First;
      Steps : Natural range 0 .. Max_Steps := 0;
      Last  : Keel.Bus.I2C.Status := Ok;
   end record;

   function Last_Bus_Status (Dev : Device) return Keel.Bus.I2C.Status
   is (Dev.Last);
   function Current (Dev : Device) return Setting is (Dev.Now);
end Keel.Drivers.VEML7700.I2C;
