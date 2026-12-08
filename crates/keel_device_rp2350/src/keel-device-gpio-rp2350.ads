--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.Gpio.RP2350 (experimental): a Keel.Device.Gpio
--  controller on the RP2350's GPIO0 .. GPIO29, numbered as on the
--  chip (GP15 is pin 15). It drives Keel.GPIO.RP2350, so that
--  package's ownership rules still hold: a pin opened here can't be
--  claimed elsewhere, and the other way round (In_Use).
--
--  Input_Pull_Down reports Not_Supported on an A2 chip (erratum
--  RP2350-E9), and the RP2350 has no open drain output.
--
--  Not tasking-safe yet: use a controller from one task only.
with Keel.GPIO;
with Keel.GPIO.RP2350;

package Keel.Device.Gpio.RP2350
  with Preelaborate, SPARK_Mode => Off
is
   type Controller is limited new Gpio.Controller with private;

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
   package Chip renames Keel.GPIO.RP2350;

   type Use_Kind is (Closed, As_Output, As_Input);

   --  One pin's HAL objects, both ready, at most one claimed
   type Slot (Id : Chip.Pin_Id := 0) is limited record
      Kind : Use_Kind := Closed;
      O    : Chip.Output_Pin (Id);
      I    : Chip.Input_Pin (Id);
   end record;

   type Slot_Array is array (Chip.Pin_Id) of Slot;

   type Controller is limited new Gpio.Controller with record
      Slots : Slot_Array :=
        [for J in Chip.Pin_Id => (Id => J, others => <>)];
   end record;
end Keel.Device.Gpio.RP2350;
