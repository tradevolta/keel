--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.WS2812.LED_Strip.Bus_Adapter (experimental): a
--  Transport_Handle on any Keel.Drivers.WS2812.Strip_Signature: the
--  RP2350's PIO transport (Keel.PIO.RP2350.WS2812, through two small
--  wrappers, as examples/device_sensors_pico2w shows) or a host fake.
--  The transport must already be open and must outlive the handle.
generic
   with package Transport is
     new Keel.Drivers.WS2812.Strip_Signature (<>);
package Keel.Device.WS2812.LED_Strip.Bus_Adapter
  with SPARK_Mode => Off
is
   type Port (Line : not null access Transport.Strip) is
     new Transport_Handle with private;

   --  In_Use: already open
   procedure Open (P : in out Port; Stat : out Keel.Device.Status);
   procedure Close (P : in out Port);

   overriding procedure Put
     (P : in out Port; Pixel : Colours.Pixel_Bits;
      Stat : out Keel.Device.Status);
   overriding procedure Latch
     (P : in out Port; Stat : out Keel.Device.Status);
private
   type Port (Line : not null access Transport.Strip) is
     new Transport_Handle with null record;
end Keel.Device.WS2812.LED_Strip.Bus_Adapter;
