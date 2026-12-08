--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.Button.Gpio (experimental): nanoFramework's
--  GpioButton. It opens its own pin on any controller, debounces
--  with Keel.GPIO.Debounce and runs Keel.Device.Button.Base. Poll it
--  at a steady rate; a press must be seen on Samples polls in a row
--  (Samples 1, the default, doesn't debounce, like nanoFramework's
--  default of no debounce time), so the debounce time is Samples
--  times the poll period. Poll at least as often as the shortest
--  window you care about.
--
--  Not tasking-safe yet: poll a button from one task only.
with Keel.GPIO;
with Keel.GPIO.Debounce;
with Keel.Time;
with Keel.Device.Gpio;

private with Keel.Device.Button.Base;

package Keel.Device.Button.Gpio
  with Preelaborate, SPARK_Mode => Off
is
   type Gpio_Button
     (Samples : Keel.GPIO.Debounce.Sample_Count := 1) is
     limited private;

   function Is_Open (B : Gpio_Button) return Boolean;

   --  Opens pin Number in Mode. A button to ground with a pull-up
   --  is pressed when Low (the defaults); with Input_Pull_Down,
   --  pass Active_High. A button held at Open reports Button_Down
   --  once it has been seen.
   procedure Open
     (B        : in out Gpio_Button;
      C        : aliased in out Keel.Device.Gpio.Controller'Class;
      Number   : Pin_Number;
      Now      : Keel.Time.Time;
      Stat     : out Status;
      Mode     : Pin_Mode := Input_Pull_Up;
      Active   : Keel.GPIO.Polarity := Keel.GPIO.Active_Low;
      Config   : Settings := (others => <>));

   procedure Close (B : in out Gpio_Button; Stat : out Status);

   --  IsHoldingEnabled, IsDoublePressEnabled and the windows
   procedure Configure (B : in out Gpio_Button; Config : Settings);
   function Current (B : Gpio_Button) return Settings;

   --  What happened since the last poll, in Event_Kind order. On a
   --  failed read, no events and the button keeps its state.
   procedure Poll
     (B      : in out Gpio_Button;
      Now    : Keel.Time.Time;
      Events : out Event_Set;
      Stat   : out Status);

   --  IsPressed, after debouncing
   function Is_Pressed (B : Gpio_Button) return Boolean;
   function Is_Holding (B : Gpio_Button) return Boolean;

private
   type Gpio_Button
     (Samples : Keel.GPIO.Debounce.Sample_Count := 1) is
   limited record
      Pin    : aliased Keel.Device.Gpio.Gpio_Pin;
      Active : Keel.GPIO.Polarity := Keel.GPIO.Active_Low;
      Config : Settings;
      Filter : Keel.GPIO.Debounce.Debouncer (Samples);
      Logic  : Keel.Device.Button.Base.State;
   end record;
end Keel.Device.Button.Gpio;
