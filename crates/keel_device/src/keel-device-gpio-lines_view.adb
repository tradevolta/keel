--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.Gpio.Lines_View
  with SPARK_Mode => Off
is
   overriding procedure Set
     (V : in out Output_View; To : Keel.GPIO.Level) is
   begin
      Write (V.Pin.all, To, V.Last);
   end Set;

   overriding function Get (V : Input_View) return Keel.GPIO.Level is
      Value : Keel.GPIO.Level;
      Stat  : Status;
   begin
      Read (V.Pin.all, Value, Stat);
      return (if Stat = Ok then Value else Keel.GPIO.Low);
   end Get;
end Keel.Device.Gpio.Lines_View;
