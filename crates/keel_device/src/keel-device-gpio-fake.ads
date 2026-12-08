--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.Gpio.Fake (experimental): a controller with no chip
--  behind it, for host tests of bindings and boards. The test plays
--  the outside world: it drives inputs and looks at outputs, makes
--  modes unsupported, and makes the next call fail.
package Keel.Device.Gpio.Fake
  with Preelaborate, SPARK_Mode => Off
is
   --  Pins 0 .. Last
   type Controller (Last : Pin_Number) is
     limited new Gpio.Controller with private;

   --  The level the outside world puts on pin N. Undriven, an input
   --  reads its pull (High for a pull-up, else Low), and an open
   --  drain output that isn't pulling Low reads High.
   procedure Drive (C : in out Controller; N : Pin_Number;
                    To : Pin_Value);
   procedure Release (C : in out Controller; N : Pin_Number);

   --  What an output drives now
   function Output_Level (C : Controller; N : Pin_Number)
     return Pin_Value;
   --  How many times an output was written
   function Writes (C : Controller; N : Pin_Number) return Natural;

   --  Refuse a mode on every pin, as the RP2350 A2 does pull-downs
   procedure Refuse (C : in out Controller; Mode : Pin_Mode);
   --  The next Open_Pin, Close_Pin, Read or Write reports this
   procedure Fail_Next (C : in out Controller; Stat : Status);

   overriding function Pin_Count (C : Controller) return Natural;
   overriding function Is_Pin_Mode_Supported
     (C : Controller; Number : Pin_Number; Mode : Pin_Mode)
      return Boolean;
   overriding function Is_Pin_Open
     (C : Controller; Number : Pin_Number) return Boolean;
   overriding procedure Open_Pin
     (C       : in out Controller;
      Number  : Pin_Number;
      Mode    : Pin_Mode;
      Initial : Pin_Value;
      Slew    : Keel.GPIO.Slew_Rate;
      Stat    : out Status);
   overriding procedure Close_Pin
     (C : in out Controller; Number : Pin_Number; Stat : out Status);
   overriding procedure Read
     (C      : in out Controller;
      Number : Pin_Number;
      Value  : out Pin_Value;
      Stat   : out Status);
   overriding procedure Write
     (C      : in out Controller;
      Number : Pin_Number;
      Value  : Pin_Value;
      Stat   : out Status);

private
   type Pin_State is record
      Open    : Boolean := False;
      Mode    : Pin_Mode := Input;
      Driven  : Boolean := False;
      Outside : Pin_Value := Keel.GPIO.Low;
      Output  : Pin_Value := Keel.GPIO.Low;
      Writes  : Natural := 0;
   end record;

   type Pin_States is array (Pin_Number range <>) of Pin_State;
   type Mode_Set is array (Pin_Mode) of Boolean;

   type Controller (Last : Pin_Number) is
     limited new Gpio.Controller with record
      Pins    : Pin_States (0 .. Last);
      Refused : Mode_Set := [others => False];
      Failing : Boolean := False;
      Failure : Status := Ok;
   end record;
end Keel.Device.Gpio.Fake;
