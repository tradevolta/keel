--  SPDX-License-Identifier: Apache-2.0
--  Register reads and writes, probes and the scan, on the sensor bus
with Keel.Bus.I2C.Registers;
with Sensor_Bus;

package Bus_Registers is new Keel.Bus.I2C.Registers
  (Sensor_Bus.Signature);
