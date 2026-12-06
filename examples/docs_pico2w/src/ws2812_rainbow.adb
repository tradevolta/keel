--  SPDX-License-Identifier: Apache-2.0
--  A rainbow that walks along 8 WS2812 ("NeoPixel") LEDs whose data
--  input is on GP21 (through a 3.3 V to 5 V level shifter for a 5 V
--  strip). PIO0's state machine 1 makes the 800 kbit/s signal.
with Keel;                   use type Keel.Status;
with Keel.Clock.RP2350;      use Keel.Clock.RP2350;
with Keel.Drivers.WS2812;    use Keel.Drivers.WS2812;
with Keel.GPIO.RP2350;
with Keel.PIO;
with Keel.PIO.RP2350;
with Keel.PIO.RP2350.WS2812;
with Keel.Time;              use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure WS2812_Rainbow is
   package Pixels renames Keel.PIO.RP2350.WS2812;

   Chain : Pixels.Strip (B => 0, M => 1, Pin => 21);

   --  The driver talks to any transport through Strip_Signature
   procedure Put (S : in out Pixels.Strip; Pixel : Pixel_Bits;
                  Stat : out Keel.Status) is
   begin
      Pixels.Put (S, Keel.PIO.Word (Pixel), Stat);
   end Put;

   procedure Latch (S : in out Pixels.Strip; Stat : out Keel.Status) is
   begin
      Pixels.Latch (S, Reset_Time, Stat);
   end Latch;

   package Transport is new Strip_Signature (Pixels.Strip, Put, Latch);
   procedure Show_Strip is new Show (Transport);

   Wheel : constant Colour_Array :=
     [(255, 0, 0), (255, 128, 0), (255, 255, 0), (0, 255, 0),
      (0, 255, 255), (0, 0, 255), (128, 0, 255), (255, 0, 128)];
   LEDs  : Colour_Array (1 .. 8);
   Shift : Natural := 0;
   Stat  : Keel.Status;
   Next  : Time;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Stat);
   Keel.Time.Bare.Start (Crystal);
   Keel.GPIO.RP2350.Enable;
   Keel.PIO.RP2350.Enable (0);
   Pixels.Open (Chain, Positive (Sys_Frequency), Stat);
   Keel.Trace.Put_Line ("WS2812 on GP21: " & Stat'Image);

   Next := Keel.Time.Bare.Clock;
   loop
      for I in LEDs'Range loop
         LEDs (I) := Wheel ((I - 1 + Shift) mod 8 + 1);
      end loop;
      Show_Strip (Chain, LEDs, Level => 32, Stat => Stat);   --  dim: 32/255
      Shift := Shift + 1;
      Next := Next + Milliseconds (100);
      Keel.Time.Bare.Wait_Until (Next);
   end loop;
end WS2812_Rainbow;
