--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device (experimental): the root of Keel's device layer. It
--  follows .NET nanoFramework's System.Device: Keel.Device.GPIO has
--  a controller that opens pins in a mode, and device bindings
--  (Keel.Device.Button, Keel.Device.LED, ...) take an open pin.
--  Unlike System.Device, every call reports a Status instead of
--  raising, and nothing runs behind your back: bindings are polled
--  with the time. Nothing here names a chip: a new chip needs only a
--  new controller (keel_device_rp2350, keel_device_stm32g4, ...).
with Keel.GPIO;
with Keel.Time;

package Keel.Device
  with Pure, SPARK_Mode
is
   --  What a device-layer call reports. Like Keel.Bus.I2C.Status,
   --  the layer has its own type and leaves Keel.Status alone.
   --  In_Use: the pin already has an owner (nanoFramework raises
   --  InvalidOperationException). Not_Open: the pin was never opened
   --  or was closed. Not_Supported: the controller or pin can't do
   --  it. Invalid_Config: a pin number or value out of range.
   --  Io_Error: the provider failed below the contract.
   --  Not_Ready: the device is there but has no result yet (an SHT4x
   --  refuses its address while it measures); try again later.
   type Status is
     (Ok,
      In_Use,
      Not_Open,
      Not_Supported,
      Invalid_Config,
      Io_Error,
      Not_Ready);

   --  System.Device.GPIO's PinValue: Keel.GPIO's Low and High
   subtype Pin_Value is Keel.GPIO.Level;

   --  System.Device.GPIO's PinMode, the ones Keel's chips offer
   type Pin_Mode is
     (Input,
      Input_Pull_Up,
      Input_Pull_Down,
      Output,
      Output_Open_Drain);

   function Is_Output (M : Pin_Mode) return Boolean is
     (M in Output | Output_Open_Drain);

   --  The input bias a mode asks for
   function Bias_Of (M : Pin_Mode) return Keel.GPIO.Pull is
     (case M is
        when Input_Pull_Up   => Keel.GPIO.Pull_Up,
        when Input_Pull_Down => Keel.GPIO.Pull_Down,
        when others          => Keel.GPIO.Floating);

   --  A pin number in the controller's own numbering
   subtype Pin_Number is Natural range 0 .. 255;

   --  A span of at least one microsecond, for windows and periods
   subtype Positive_Span is
     Keel.Time.Time_Span range 1 .. Keel.Time.Time_Span'Last;
end Keel.Device;
