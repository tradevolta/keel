--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.LED.GPIO (experimental): an LED on a pin of any
--  controller. It opens its own pin as an output, dark from the
--  start. While it blinks, call Update on every poll; it writes the
--  pin only when the LED changes. On, Off, Set and Toggle stop a
--  blink.
--
--  Not tasking-safe yet: drive an LED from one task only.
with Keel.GPIO;
with Keel.Time;
with Keel.Device.GPIO;

package Keel.Device.LED.GPIO
  with Preelaborate, SPARK_Mode => Off
is
   type GPIO_LED is limited private;

   function Is_Open (D : GPIO_LED) return Boolean;

   --  Mode is Output, or Output_Open_Drain for an LED from the
   --  supply to the pin (then Active_Low)
   procedure Open
     (D      : in out GPIO_LED;
      C      : aliased in out Keel.Device.GPIO.Controller'Class;
      Number : Pin_Number;
      Stat   : out Status;
      Active : Keel.GPIO.Polarity := Keel.GPIO.Active_High;
      Mode   : Pin_Mode := Output);

   procedure Close (D : in out GPIO_LED; Stat : out Status);

   procedure On (D : in out GPIO_LED; Stat : out Status);
   procedure Off (D : in out GPIO_LED; Stat : out Status);
   procedure Set (D : in out GPIO_LED; Lit : Boolean;
                  Stat : out Status);
   procedure Toggle (D : in out GPIO_LED; Stat : out Status);

   procedure Blink
     (D      : in out GPIO_LED;
      Period : Blink_Period;
      Duty   : Percent;
      Now    : Keel.Time.Time;
      Stat   : out Status);

   procedure Update
     (D    : in out GPIO_LED;
      Now  : Keel.Time.Time;
      Stat : out Status);

   --  Stops a blink and leaves the LED dark
   procedure Stop (D : in out GPIO_LED; Stat : out Status);

   function Is_On (D : GPIO_LED) return Boolean;
   function Is_Blinking (D : GPIO_LED) return Boolean;

private
   type GPIO_LED is limited record
      Pin    : Keel.Device.GPIO.GPIO_Pin;
      Active : Keel.GPIO.Polarity := Keel.GPIO.Active_High;
      Lit    : Boolean := False;
      Blinks : Blinker;
   end record;
end Keel.Device.LED.GPIO;
