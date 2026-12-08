--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.LED.Gpio (experimental): an LED on a pin of any
--  controller. It opens its own pin as an output, dark from the
--  start. While it blinks, call Update on every poll; it writes the
--  pin only when the LED changes. On, Off, Set and Toggle stop a
--  blink.
--
--  Not tasking-safe yet: drive an LED from one task only.
with Keel.GPIO;
with Keel.Time;
with Keel.Device.Gpio;

package Keel.Device.LED.Gpio
  with Preelaborate, SPARK_Mode => Off
is
   type Gpio_LED is limited private;

   function Is_Open (D : Gpio_LED) return Boolean;

   --  Mode is Output, or Output_Open_Drain for an LED from the
   --  supply to the pin (then Active_Low)
   procedure Open
     (D      : in out Gpio_LED;
      C      : aliased in out Keel.Device.Gpio.Controller'Class;
      Number : Pin_Number;
      Stat   : out Status;
      Active : Keel.GPIO.Polarity := Keel.GPIO.Active_High;
      Mode   : Pin_Mode := Output);

   procedure Close (D : in out Gpio_LED; Stat : out Status);

   procedure On (D : in out Gpio_LED; Stat : out Status);
   procedure Off (D : in out Gpio_LED; Stat : out Status);
   procedure Set (D : in out Gpio_LED; Lit : Boolean;
                  Stat : out Status);
   procedure Toggle (D : in out Gpio_LED; Stat : out Status);

   procedure Blink
     (D      : in out Gpio_LED;
      Period : Blink_Period;
      Duty   : Percent;
      Now    : Keel.Time.Time;
      Stat   : out Status);

   procedure Update
     (D    : in out Gpio_LED;
      Now  : Keel.Time.Time;
      Stat : out Status);

   --  Stops a blink and leaves the LED dark
   procedure Stop (D : in out Gpio_LED; Stat : out Status);

   function Is_On (D : Gpio_LED) return Boolean;
   function Is_Blinking (D : Gpio_LED) return Boolean;

private
   type Gpio_LED is limited record
      Pin    : Keel.Device.Gpio.Gpio_Pin;
      Active : Keel.GPIO.Polarity := Keel.GPIO.Active_High;
      Lit    : Boolean := False;
      Blinks : Blinker;
   end record;
end Keel.Device.LED.Gpio;
