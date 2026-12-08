--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.Button (experimental): a push button, after .NET
--  nanoFramework's Iot.Device.Button. The same six events, in the
--  same order; the same flags and defaults. Where nanoFramework
--  raises C# events from an interrupt and a timer, Keel hands back
--  the events of each poll as a set, so nothing runs behind the
--  program's back and the logic is proved with SPARK.
--
--    Keel.Device.Button.Base  the logic, no pins: ButtonBase
--    Keel.Device.Button.Gpio  a button on a Gpio_Pin: GpioButton
package Keel.Device.Button
  with Pure, SPARK_Mode
is
   --  ButtonDown, Holding (Started), ButtonUp, Press, Holding
   --  (Completed) and DoublePress, in the order nanoFramework raises
   --  them when they come together
   type Event_Kind is
     (Button_Down,
      Holding_Started,
      Button_Up,
      Press,
      Holding_Completed,
      Double_Press);

   type Event_Set is array (Event_Kind) of Boolean;

   No_Events : constant Event_Set := [others => False];

   function Is_Empty (E : Event_Set) return Boolean is
     (for all K in Event_Kind => not E (K));

   --  nanoFramework's defaults: 1.5 s and 2 s, in microseconds
   Default_Double_Press : constant Positive_Span := 1_500_000;
   Default_Holding      : constant Positive_Span := 2_000_000;

   --  IsHoldingEnabled and IsDoublePressEnabled are off by default,
   --  as in nanoFramework. A program may change them between polls.
   type Settings is record
      Double_Press         : Positive_Span := Default_Double_Press;
      Holding              : Positive_Span := Default_Holding;
      Holding_Enabled      : Boolean := False;
      Double_Press_Enabled : Boolean := False;
   end record;
end Keel.Device.Button;
