--  SPDX-License-Identifier: Apache-2.0
--  Keel.Drivers.BME280.I2C: the BME280 on an I2C bus. Initialize
--  checks the chip and reads its calibration; a measurement is a
--  Start, a wait of Measure_Time, and a Collect.
generic
   with package Bus is new Keel.Bus.I2C.Controller_Signature (<>);
package Keel.Drivers.BME280.I2C
  with SPARK_Mode
is
   type Device is limited private;

   function Last_Bus_Status (Dev : Device) return Keel.Bus.I2C.Status;
   function Ready (Dev : Device) return Boolean;

   --  Check the chip's identity, read its calibration and set the
   --  humidity oversampling. Wrong_Chip: the id register isn't 0x60.
   procedure Initialize
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      Stat : out Reading_Status;
      Addr : Device_Address := Default_Address)
     with Post => (if Stat = Ok then Ready (Dev));

   --  Start one measurement in forced mode. The result is ready
   --  Measure_Time later.
   procedure Start
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      Stat : out Reading_Status)
     with Pre => Ready (Dev);

   --  Read and compensate the measurement. Not_Ready: the status
   --  register's measuring bit is still set.
   procedure Collect
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      R    : out Reading;
      Stat : out Reading_Status)
     with Pre => Ready (Dev);
private
   type Device is limited record
      Addr  : Device_Address := Default_Address;
      Cal   : Calibration;
      Valid : Boolean := False;
      Last  : Keel.Bus.I2C.Status := Ok;
   end record;

   function Last_Bus_Status (Dev : Device) return Keel.Bus.I2C.Status
   is (Dev.Last);
   function Ready (Dev : Device) return Boolean is (Dev.Valid);
end Keel.Drivers.BME280.I2C;
