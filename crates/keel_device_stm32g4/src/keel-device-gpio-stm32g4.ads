--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.Gpio.STM32G4 (experimental): a Keel.Device.Gpio
--  controller on the STM32G474. Pins are numbered port by port,
--  sixteen to a port: PA0 .. PA15 are 0 .. 15, PB0 is 16, PC0 is
--  32, and so on (Number_Of gives the number). It drives
--  Keel.GPIO.STM32G4, so that package's ownership rules still hold,
--  and opening a pin turns its port's clock on.
--
--  Only the pins that the NUCLEO-G474RE's LQFP64 package brings out
--  and that are free to use are supported: PA0 .. PA15 but PA13 and
--  PA14 (the debug probe's SWDIO and SWCLK), PB0 .. PB15,
--  PC0 .. PC15, and PD2. Any other number reports Not_Supported.
--  Output_Open_Drain is supported.
--
--  Not tasking-safe yet: use a controller from one task only.
with Keel.GPIO;
with Keel.GPIO.STM32G4;

package Keel.Device.Gpio.STM32G4
  with Preelaborate, SPARK_Mode => Off
is
   package Chip renames Keel.GPIO.STM32G4;

   function Number_Of
     (Port : Chip.Port_Id; Pin : Chip.Pin_Number) return Pin_Number
   is (Chip.Port_Id'Pos (Port) * 16 + Natural (Pin));

   --  True for the pins this controller opens
   function Is_Usable (Number : Pin_Number) return Boolean;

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
   type Use_Kind is (Closed, As_Output, As_Open_Drain, As_Input);

   --  One pin's HAL objects, both ready, at most one claimed
   type Slot
     (Port : Chip.Port_Id := Chip.A;
      Pin  : Chip.Pin_Number := 0) is
   limited record
      Kind : Use_Kind := Closed;
      O    : Chip.Output_Pin (Port, Pin);
      I    : Chip.Input_Pin (Port, Pin);
   end record;

   type Slot_Array is
     array (Chip.Port_Id, Chip.Pin_Number) of Slot;

   type Controller is limited new Gpio.Controller with record
      Slots : Slot_Array :=
        [for P in Chip.Port_Id =>
           [for N in Chip.Pin_Number =>
              (Port => P, Pin => N, others => <>)]];
   end record;
end Keel.Device.Gpio.STM32G4;
