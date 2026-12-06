--  SPDX-License-Identifier: Apache-2.0
--  Copy a buffer to another with a DMA channel, memory to memory.
--  The buffers are lent to the DMA for the transfer and reclaimed
--  with the receipt that Wait hands back, so the program can't touch
--  them while the DMA owns them.
with Interfaces;      use Interfaces;
with Keel;            use type Keel.Status;
with Keel.Clock.RP2350;
with Keel.DMA;        use Keel.DMA;
with Keel.DMA.Buffers;
with Keel.DMA.RP2350; use Keel.DMA.RP2350;
with Keel.Time.Bare;
with Keel.Trace;

procedure DMA_Copy is
   package Bytes is new Keel.DMA.Buffers (Unsigned_8, Elements => 256);
   use Bytes;

   Source, Target : Buffer;
   From, To       : Region;
   Done           : Receipt;
   Ch             : constant Channel := 0;
   Stat           : Keel.Status;
   Same           : Boolean := True;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.DMA.RP2350.Enable;
   Claim (Ch, Stat);
   Keel.Trace.Put_Line ("channel 0: " & Stat'Image);

   for I in Index loop
      Put (Source, I, Unsigned_8 (I));
   end loop;
   Fill (Target, 0);

   Lend (Source, From);
   Lend (Target, To);
   Start (Ch, (From  => From, To => To, Size => Byte, Count => 256,
               others => <>), Stat);
   Keel.Trace.Put_Line ("start: " & Stat'Image);
   Wait (Ch, Done);
   Reclaim (Source, Done);
   Reclaim (Target, Done);

   for I in Index loop
      Same := Same and then Get (Target, I) = Get (Source, I);
   end loop;
   Keel.Trace.Put_Line ("moved" & Moved (Done)'Image & " bytes, copy "
                        & (if Same then "matches" else "differs"));
   loop
      null;
   end loop;
end DMA_Copy;
