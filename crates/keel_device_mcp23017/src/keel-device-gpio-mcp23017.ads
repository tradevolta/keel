--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.Gpio.MCP23017 (experimental): a 16-pin I2C expander
--  as a Keel.Device.Gpio controller. The controller borrows a bus
--  and is bound to one 7-bit address; several controllers can share
--  the same bus, each at its own address.
--
--  The MCP23017 has push-pull outputs and pull-ups, but no pull-downs
--  and no open-drain outputs: Input_Pull_Down and Output_Open_Drain
--  report Not_Supported. Slew is accepted and ignored.
--
--  Not tasking-safe: a controller and its pins belong to one task.
--  The bus and the controller must outlive every Gpio_Pin opened on
--  it. A failed transfer leaves the shadow registers invalid; the
--  next call reads them back from the device before changing them.
with Keel.Bus.I2C;
with Keel.Bus.I2C.Device;
with Keel.Bus.I2C.Device_Registers;
with Keel.GPIO;

generic
   with package Bus is new Keel.Bus.I2C.Controller_Signature (<>);
package Keel.Device.Gpio.MCP23017
  with SPARK_Mode => Off
is
   --  The MCP23017 answers at 0x20 .. 0x27, set by A2, A1 and A0
   subtype Chip_Address is
     Keel.Bus.I2C.Device_Address range 16#20# .. 16#27#;

   type Controller
     (Port    : not null access Bus.Controller;
      Address : Chip_Address)
   is limited new Keel.Device.Gpio.Controller with private;

   overriding function Pin_Count (C : Controller) return Natural;
   overriding function Is_Pin_Mode_Supported
     (C      : Controller;
      Number : Keel.Device.Pin_Number;
      Mode   : Keel.Device.Pin_Mode) return Boolean;
   overriding function Is_Pin_Open
     (C : Controller; Number : Keel.Device.Pin_Number) return Boolean;
   overriding procedure Open_Pin
     (C       : in out Controller;
      Number  : Keel.Device.Pin_Number;
      Mode    : Keel.Device.Pin_Mode;
      Initial : Keel.Device.Pin_Value;
      Slew    : Keel.GPIO.Slew_Rate;
      Stat    : out Keel.Device.Status);
   overriding procedure Close_Pin
     (C      : in out Controller;
      Number : Keel.Device.Pin_Number;
      Stat   : out Keel.Device.Status);
   overriding procedure Read
     (C      : in out Controller;
      Number : Keel.Device.Pin_Number;
      Value  : out Keel.Device.Pin_Value;
      Stat   : out Keel.Device.Status);
   overriding procedure Write
     (C      : in out Controller;
      Number : Keel.Device.Pin_Number;
      Value  : Keel.Device.Pin_Value;
      Stat   : out Keel.Device.Status);

   --  The bus result behind the last Io_Error, for diagnostics
   function Last_Bus_Status (C : Controller) return Keel.Bus.I2C.Status;

private
   use Keel.Bus.I2C;

   package Link is new Keel.Bus.I2C.Device (Bus);
   package Registers is new Keel.Bus.I2C.Device_Registers (Link);

   type Port_Index is (A, B);
   type Pin_Index is range 0 .. 15;
   type Open_Array is array (Pin_Index) of Boolean;
   type Output_Array is array (Pin_Index) of Boolean;
   type Byte_Array_2 is array (Port_Index) of Byte;

   type Controller
     (Port    : not null access Bus.Controller;
      Address : Chip_Address)
   is limited new Keel.Device.Gpio.Controller with record
      Open           : Open_Array := [others => False];
      Outputs        : Output_Array := [others => False];
      Shadow_Valid   : Boolean := False;
      Directions     : Byte_Array_2 := [others => 16#FF#];
      Pull_Ups       : Byte_Array_2 := [others => 0];
      Output_Latches : Byte_Array_2 := [others => 0];
      Last_Bus       : Keel.Bus.I2C.Status := Keel.Bus.I2C.Ok;
      Dev            : Link.Device (Port => Port, Addr => Address);
   end record;
end Keel.Device.Gpio.MCP23017;
