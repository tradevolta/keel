--  SPDX-License-Identifier: Apache-2.0
with Keel.Clock.RP2350;
with Keel.DMA;            use Keel.DMA;
with Keel.DMA.Buffers;
with Keel.DMA.Ping_Pong;  use Keel.DMA.Ping_Pong;
with Keel.DMA.RP2350;
with Keel.PIO;            use Keel.PIO;
with Keel.PIO.I2S_Out_Program;
with Keel.PIO.PDM_In_Program;
with Keel.PIO.RP2350;     use Keel.PIO.RP2350;

package body Keel.Audio.RP2350 is
   package DMA renames Keel.DMA.RP2350;
   package I2S renames Keel.PIO.I2S_Out_Program;
   package PDM renames Keel.PIO.PDM_In_Program;

   Audio_Block : constant Block := 0;
   Speaker_SM  : constant Machine := 0;
   Mic_SM      : constant Machine := 1;
   Mic_Channel : constant DMA.Channel := 6;
   Out_Channel : constant DMA.Channel := 7;

   --  The rings: each the size of two halves, on a multiple of its
   --  size, as a DMA ring must be (12.6.2.2.1)
   Mic_Words : constant := 2 * PDM_Half'Length;
   Mic_Wrap  : constant := 14;
   Out_Words : constant := 2 * Frame_Half'Length;
   Out_Wrap  : constant := 13;
   pragma Compile_Time_Error
     (Mic_Words * 4 /= 2**Mic_Wrap or else Out_Words * 4 /= 2**Out_Wrap,
      "each ring is two halves, a power of two bytes");

   package Mic_Buffers is new Keel.DMA.Buffers (Bits_32, Mic_Words);
   package Out_Buffers is new Keel.DMA.Buffers (Bits_32, Out_Words);

   --  An object of a buffer type can't take an Alignment clause
   --  itself, so each ring is the only field of an aligned record
   type Mic_Box is limited record
      B : Mic_Buffers.Buffer;
   end record
     with Alignment => 2**Mic_Wrap;
   type Out_Box is limited record
      B : Out_Buffers.Buffer;
   end record
     with Alignment => 2**Out_Wrap;
   Mic_Boxed : Mic_Box;
   Out_Boxed : Out_Box;
   Mic_Ring  : Mic_Buffers.Buffer renames Mic_Boxed.B;
   Out_Ring  : Out_Buffers.Buffer renames Out_Boxed.B;

   Mic_On, Out_On     : Boolean := False;
   Mic_Clock, Mic_Data : Pin_Id := 0;
   Out_Clock, Out_Data : Pin_Id := 0;
   Mic_Cursor         : Cursor;
   Out_Cursor         : Cursor;

   function Microphone_Open return Boolean is (Mic_On);
   function Speaker_Open return Boolean is (Out_On);

   --  The divider for Rate cycles a second, if clk_sys makes it
   --  exactly: Clock * 256 / Rate is a whole number
   procedure Exact_Divider
     (Rate : Positive; D : out Divider; Stat : out Status)
   is
      Clock : constant Positive :=
        Positive (Keel.Clock.RP2350.Sys_Frequency);
   begin
      D := (Int => 1, Frac => 0);
      if Long_Long_Integer (Clock) * 256 mod Long_Long_Integer (Rate) /= 0
        or else Clock / Rate > 65_535
      then
         Stat := Not_Supported;
      else
         D := Divider_For (Clock, Rate);
         Stat := Ok;
      end if;
   end Exact_Divider;

   --  PIO0 out of reset, once, and the DMA
   procedure Enable_Blocks is
   begin
      if not Is_Enabled (Audio_Block) then
         Enable (Audio_Block);
      end if;
      if not DMA.Is_Enabled then
         DMA.Enable;
      end if;
   end Enable_Blocks;

   procedure Open_Microphone (Clock, Data : Pin_Id; Stat : out Status)
   is
      Offset : Address;
      Rate   : Divider;
      Ring   : Region;
   begin
      Exact_Divider
        (PDM_Clock (Sample_Rate) * PDM.Cycles_Per_Bit, Rate, Stat);
      if Stat /= Ok then
         return;
      end if;
      Enable_Blocks;
      Claim (Audio_Block, Mic_SM, Stat);
      if Stat = Ok then
         DMA.Claim (Mic_Channel, Stat);
      end if;
      if Stat = Ok then
         Use_Pin (Audio_Block, Clock, Stat);
      end if;
      if Stat = Ok then
         Use_Pin (Audio_Block, Data, Stat);
      end if;
      if Stat = Ok then
         Load (Audio_Block, PDM.Code, Offset, Stat);
      end if;
      if Stat /= Ok then
         return;
      end if;
      Configure
        (Audio_Block, Mic_SM, PDM.Code, Offset,
         (Clock          => Rate,
          Side_Base      => Clock,
          In_Base        => Data,
          --  The first bit in ends up at the top of its word
          In_Shift       => Shift_Left,
          Autopush       => True,
          Push_Threshold => 32,
          FIFO           => Join_RX,
          others         => <>));
      --  CLK an output, DAT an input
      Set_Directions (Audio_Block, Mic_SM, Clock, 1, 1);
      Set_Directions (Audio_Block, Mic_SM, Data, 1, 0);

      --  The DMA goes round the ring, a half a round, for ever
      Mic_Buffers.Lend (Mic_Ring, Ring);
      DMA.Start
        (Mic_Channel,
         (From     => Register (RX_FIFO (Audio_Block, Mic_SM)),
          To       => Ring,
          Size     => Keel.DMA.Word,
          Count    => PDM_Half'Length,
          Paced_By => DMA.Request (RX_DREQ (Audio_Block, Mic_SM)),
          Mode     => DMA.Repeat,
          Wrap     => Mic_Wrap,
          others   => <>),
         Stat);
      if Stat /= Ok then
         return;
      end if;
      Mic_Cursor := (others => <>);
      Mic_Clock := Clock;
      Mic_Data := Data;
      Start (Audio_Block, Mic_SM);
      Mic_On := True;
   end Open_Microphone;

   function Heard return Boolean is
     (Ready (Mic_Cursor, DMA.Rounds (Mic_Channel)));

   procedure Listen (Bits : out PDM_Half; Whole : out Boolean) is
      First : Natural;
   begin
      Catch_Up (Mic_Cursor, DMA.Rounds (Mic_Channel));
      First := Natural (Half_Of (Mic_Cursor.Next)) * PDM_Half'Length;
      for I in Bits'Range loop
         Bits (I) := Mic_Buffers.Peek (Mic_Ring, First + I);
      end loop;
      Finish (Mic_Cursor, DMA.Rounds (Mic_Channel), Whole);
   end Listen;

   function Microphone_Lost return Natural is (Mic_Cursor.Lost);
   function Microphone_Halves return Natural is (Mic_Cursor.Next);

   procedure Open_Speaker (Clock, Data : Pin_Id; Stat : out Status) is
      Offset : Address;
      Rate   : Divider;
      Ring   : Region;
   begin
      Exact_Divider
        (Bit_Clock (Sample_Rate) * I2S.Cycles_Per_Bit, Rate, Stat);
      if Stat /= Ok then
         return;
      end if;
      Enable_Blocks;
      Claim (Audio_Block, Speaker_SM, Stat);
      if Stat = Ok then
         DMA.Claim (Out_Channel, Stat);
      end if;
      if Stat = Ok then
         Use_Pin (Audio_Block, Clock, Stat);
      end if;
      if Stat = Ok then
         Use_Pin (Audio_Block, Clock + 1, Stat);
      end if;
      if Stat = Ok then
         Use_Pin (Audio_Block, Data, Stat);
      end if;
      if Stat = Ok then
         Load (Audio_Block, I2S.Code, Offset, Stat);
      end if;
      if Stat /= Ok then
         return;
      end if;
      Configure
        (Audio_Block, Speaker_SM, I2S.Code, Offset,
         (Clock          => Rate,
          Out_Base       => Data,
          Out_Count      => 1,
          Side_Base      => Clock,
          --  The left sample's top bit goes first
          Out_Shift      => Shift_Left,
          Autopull       => True,
          Pull_Threshold => 32,
          FIFO           => Join_TX,
          others         => <>));
      Set_Directions (Audio_Block, Speaker_SM, Clock, 2, 2#11#);
      Set_Directions (Audio_Block, Speaker_SM, Data, 1, 1);
      --  Start at Entry, which sets X for the first sample
      Execute
        (Audio_Block, Speaker_SM,
         I2S.Asm.Jmp (Offset + I2S.Entry_Slot, Side => I2S.Left_High));

      --  Silence in both halves, then round and round
      Out_Buffers.Fill (Out_Ring, 0);
      Out_Buffers.Lend (Out_Ring, Ring);
      DMA.Start
        (Out_Channel,
         (From     => Ring,
          To       => Register (TX_FIFO (Audio_Block, Speaker_SM)),
          Size     => Keel.DMA.Word,
          Count    => Frame_Half'Length,
          Paced_By => DMA.Request (TX_DREQ (Audio_Block, Speaker_SM)),
          Mode     => DMA.Repeat,
          Wrap     => Out_Wrap,
          others   => <>),
         Stat);
      if Stat /= Ok then
         return;
      end if;
      Out_Cursor := (others => <>);
      Out_Clock := Clock;
      Out_Data := Data;
      Start (Audio_Block, Speaker_SM);
      Out_On := True;
   end Open_Speaker;

   function Wants return Boolean is
     (Ready (Out_Cursor, DMA.Rounds (Out_Channel)));

   procedure Play (Frames : Frame_Half; Whole : out Boolean) is
      First : Natural;
   begin
      Catch_Up (Out_Cursor, DMA.Rounds (Out_Channel));
      First := Natural (Half_Of (Out_Cursor.Next)) * Frame_Half'Length;
      for I in Frames'Range loop
         Out_Buffers.Poke (Out_Ring, First + I, Frames (I));
      end loop;
      Finish (Out_Cursor, DMA.Rounds (Out_Channel), Whole);
   end Play;

   function Speaker_Lost return Natural is (Out_Cursor.Lost);
   function Speaker_Halves return Natural is (Out_Cursor.Next);

   function Image (N : Natural) return String is
      S : constant String := Natural'Image (N);
   begin
      return S (S'First + 1 .. S'Last);
   end Image;

   function GP (Id : Pin_Id) return String is
     ("GP" & Image (Natural (Id)));

   function Microphone_Name return String is
     ("PDM 3.072 MHz on " & GP (Mic_Clock) & "/" & GP (Mic_Data)
      & ", PIO0 SM1, DMA" & Natural'Image (Natural (Mic_Channel)));

   function Speaker_Name return String is
     ("I2S" & Natural'Image (Sample_Rate) & " Hz on " & GP (Out_Clock)
      & "/" & GP (Out_Clock + 1) & "/" & GP (Out_Data)
      & ", PIO0 SM0, DMA" & Natural'Image (Natural (Out_Channel)));
end Keel.Audio.RP2350;
