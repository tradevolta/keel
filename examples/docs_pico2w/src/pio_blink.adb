--  SPDX-License-Identifier: Apache-2.0
--  A two-instruction PIO program that blinks GP15 by itself: SET the
--  pin high and wait 31 cycles, SET it low and wait 31 cycles, wrap.
--  The machine's clock is divided right down so you can see it.
with Keel;             use type Keel.Status;
with Keel.Clock.RP2350;
with Keel.GPIO.RP2350;
with Keel.PIO;         use Keel.PIO;
with Keel.PIO.Assembler;
with Keel.PIO.RP2350;  use Keel.PIO.RP2350;
with Keel.Time.Bare;
with Keel.Trace;

procedure PIO_Blink is
   package Asm is new Keel.PIO.Assembler;
   use Asm;

   Blink : constant Program :=
     (Last        => 1,
      Code        => [Set (Pins, 1, Idle => 31),
                      Set (Pins, 0, Idle => 31)],
      Wrap_Target => 0,
      Wrap        => 1,
      others      => <>);

   B      : constant Block := 0;
   M      : constant Machine := 0;
   LED    : constant Pin_Id := 15;
   Offset : Address;
   Stat   : Keel.Status;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;
   Enable (B);

   Load (B, Blink, Offset, Stat);
   Keel.Trace.Put_Line ("load: " & Stat'Image & " at" & Offset'Image);
   Claim (B, M, Stat);
   Use_Pin (B, LED, Stat);
   Configure (B, M, Blink, Offset,
              (Clock     => (Int => 65_536, Frac => 0),
               Set_Base  => LED,
               Set_Count => 1,
               others    => <>));
   Set_Directions (B, M, LED, 1, Outputs => 1);   --  GP15 an output
   Start (B, M);
   Keel.Trace.Put_Line ("PIO0 SM0 is blinking GP15; the CPU is free");
   loop
      null;
   end loop;
end PIO_Blink;
