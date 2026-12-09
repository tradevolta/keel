--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.Gpio (experimental): pins at run time, after .NET
--  nanoFramework's System.Device.Gpio. A Controller opens pins by
--  number in a Pin_Mode; a Gpio_Pin is the handle a board passes to
--  device bindings, which never name a chip. Calls report a Status
--  instead of raising. Keel.GPIO's signatures stay the zero-cost
--  path for code that binds a pin at compile time.
--
--  Not tasking-safe yet: a controller and its pins belong to one
--  task, or to the main loop. A program that shares one between
--  tasks must guard every call itself.
with Keel.GPIO;

package Keel.Device.Gpio
  with Preelaborate, SPARK_Mode => Off
is
   --  GpioController's operations, by pin number. A chip crate or a
   --  test fake implements them; programs mostly use Gpio_Pin.
   type Controller is limited interface;

   --  Pins are numbered 0 .. Pin_Count - 1
   function Pin_Count (C : Controller) return Natural is abstract;

   function Is_Pin_Mode_Supported
     (C      : Controller;
      Number : Pin_Number;
      Mode   : Pin_Mode) return Boolean is abstract;

   function Is_Pin_Open
     (C      : Controller;
      Number : Pin_Number) return Boolean is abstract;

   --  An output starts at Initial, so it never glitches
   procedure Open_Pin
     (C       : in out Controller;
      Number  : Pin_Number;
      Mode    : Pin_Mode;
      Initial : Pin_Value;
      Slew    : Keel.GPIO.Slew_Rate;
      Stat    : out Status) is abstract;

   procedure Close_Pin
     (C      : in out Controller;
      Number : Pin_Number;
      Stat   : out Status) is abstract;

   --  An input's level; an output's driven level, or, open drain,
   --  the level on the pin
   procedure Read
     (C      : in out Controller;
      Number : Pin_Number;
      Value  : out Pin_Value;
      Stat   : out Status) is abstract;

   --  Not_Supported on an input
   procedure Write
     (C      : in out Controller;
      Number : Pin_Number;
      Value  : Pin_Value;
      Stat   : out Status) is abstract;

   --  What a pin can do, as one value an OS can inspect before it
   --  configures a device. The default is built from
   --  Is_Pin_Mode_Supported; an adapter with more to say (interrupts,
   --  drive strength, ...) can override it.
   type Mode_Set is array (Pin_Mode) of Boolean;

   type Pin_Capabilities is record
      Modes : Mode_Set;
   end record;

   function Get_Pin_Capabilities
     (C : Controller'Class; Number : Pin_Number)
      return Pin_Capabilities;

   --  Controller-wide features. Interrupts and pin muxing are false
   --  until an adapter reports them; Pin_Count is always available.
   type Controller_Capabilities is record
      Pin_Count  : Natural;
      Interrupts : Boolean;
      Pin_Muxing : Boolean;
   end record;

   function Get_Controller_Capabilities
     (C : Controller'Class) return Controller_Capabilities;

   --  GpioPin: a handle to one open pin. It borrows its controller
   --  and must not outlive it; it is limited, so it can't be copied.
   type Gpio_Pin is limited private;

   function Is_Open (P : Gpio_Pin) return Boolean;

   --  In_Use if P is already open (close it first) or the pin has
   --  another owner; Invalid_Config if Number >= Pin_Count;
   --  Not_Supported if the pin can't take Mode
   procedure Open_Pin
     (C       : aliased in out Controller'Class;
      Number  : Pin_Number;
      Mode    : Pin_Mode;
      P       : in out Gpio_Pin;
      Stat    : out Status;
      Initial : Pin_Value := Keel.GPIO.Low;
      Slew    : Keel.GPIO.Slew_Rate := Keel.GPIO.Slow)
     with Post => (if Stat = Ok then Is_Open (P));

   procedure Close_Pin (P : in out Gpio_Pin; Stat : out Status)
     with Post => (if Stat = Ok then not Is_Open (P));

   procedure Read
     (P     : in out Gpio_Pin;
      Value : out Pin_Value;
      Stat  : out Status);

   procedure Write
     (P     : in out Gpio_Pin;
      Value : Pin_Value;
      Stat  : out Status);

   procedure Toggle (P : in out Gpio_Pin; Stat : out Status);

   function Get_Pin_Number (P : Gpio_Pin) return Pin_Number
     with Pre => Is_Open (P);
   function Get_Pin_Mode (P : Gpio_Pin) return Pin_Mode
     with Pre => Is_Open (P);

private
   type Controller_Ref is access all Controller'Class
     with Storage_Size => 0;

   type Gpio_Pin is limited record
      C      : Controller_Ref := null;
      Number : Pin_Number := 0;
      Mode   : Pin_Mode := Input;
   end record;
end Keel.Device.Gpio;
