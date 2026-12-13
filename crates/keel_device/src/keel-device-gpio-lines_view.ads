--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.GPIO.Lines_View (experimental): an open GPIO_Pin seen
--  as a Keel.GPIO.Lines line, so code written for Keel.GPIO.Lines
--  runs over any controller. Those interfaces have no status: a
--  failed Set is dropped (Last_Status keeps it) and a failed Get
--  reads Low. Check the pin with GPIO.Read when it matters.
with Keel.GPIO.Lines;

package Keel.Device.GPIO.Lines_View
  with Preelaborate, SPARK_Mode => Off
is
   type Output_View (Pin : not null access GPIO_Pin) is
     limited new Keel.GPIO.Lines.Output_Line with record
      Last : Status := Ok;
   end record;

   overriding procedure Set
     (V : in out Output_View; To : Keel.GPIO.Level);

   function Last_Status (V : Output_View) return Status is (V.Last);

   type Input_View (Pin : not null access GPIO_Pin) is
     limited new Keel.GPIO.Lines.Input_Line with null record;

   overriding function Get (V : Input_View) return Keel.GPIO.Level;
end Keel.Device.GPIO.Lines_View;
