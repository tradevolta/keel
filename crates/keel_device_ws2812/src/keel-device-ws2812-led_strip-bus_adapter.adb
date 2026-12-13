--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.WS2812.LED_Strip.Bus_Adapter
  with SPARK_Mode => Off
is
   use type Keel.Status;

   procedure Open (P : in out Port; Stat : out Keel.Device.Status) is
   begin
      if P.Opened then
         Stat := In_Use;
      else
         P.Opened := True;
         Stat := Ok;
      end if;
   end Open;

   procedure Close (P : in out Port) is
   begin
      P.Opened := False;
   end Close;

   overriding procedure Put
     (P : in out Port; Pixel : Colours.Pixel_Bits;
      Stat : out Keel.Device.Status)
   is
      S : Keel.Status;
   begin
      if not P.Opened then
         Stat := Not_Open;
         return;
      end if;
      Transport.Put (P.Line.all, Pixel, S);
      Stat := (if S = Keel.Ok then Ok else Io_Error);
   end Put;

   overriding procedure Latch
     (P : in out Port; Stat : out Keel.Device.Status)
   is
      S : Keel.Status;
   begin
      if not P.Opened then
         Stat := Not_Open;
         return;
      end if;
      Transport.Latch (P.Line.all, S);
      Stat := (if S = Keel.Ok then Ok else Io_Error);
   end Latch;
end Keel.Device.WS2812.LED_Strip.Bus_Adapter;
