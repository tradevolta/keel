--  SPDX-License-Identifier: Apache-2.0
with Interfaces;          use Interfaces;
with Keel.Clock;
with Keel.Clock.STM32G4;
with Keel.DMA;            use Keel.DMA;
with Keel.DMA.Buffers;
with Keel.DMA.Ping_Pong;  use Keel.DMA.Ping_Pong;
with Keel.DMA.STM32G4;
with Keel.GPIO.STM32G4;   use Keel.GPIO.STM32G4;
with STM32G4_SVD;         use STM32G4_SVD;
with STM32G4_SVD.RCC;     use STM32G4_SVD.RCC;
with STM32G4_SVD.SPI;     use STM32G4_SVD.SPI;

package body Keel.Audio.STM32G4 is
   package DMA renames Keel.DMA.STM32G4;

   Mic : SPI_Peripheral renames SPI2_Periph;
   Amp : SPI_Peripheral renames SPI3_Periph;

   Mic_Channel : constant DMA.Channel := 5;
   Out_Channel : constant DMA.Channel := 6;
   --  DMAMUX1's requests (RM0440 Rev 9, 13.3.2, Table 93)
   SPI2_RX : constant DMA.Request := 12;
   SPI3_TX : constant DMA.Request := 15;

   --  I2S2 on AF5 and I2S3 on AF6 (STM32G474 pin data)
   I2S2_AF : constant Alternate_Function := 5;
   I2S3_AF : constant Alternate_Function := 6;

   --  The rings, of 16-bit halves of a frame as DR gives and takes
   --  them: two halves each
   Mic_Halfwords : constant := 2 * 2 * PDM_Half'Length;
   Out_Halfwords : constant := 2 * 2 * Frame_Half'Length;
   package Mic_Buffers is
     new Keel.DMA.Buffers (Unsigned_16, Mic_Halfwords);
   package Out_Buffers is
     new Keel.DMA.Buffers (Unsigned_16, Out_Halfwords);
   Mic_Ring : Mic_Buffers.Buffer;
   Out_Ring : Out_Buffers.Buffer;

   Mic_On, Out_On : Boolean := False;
   Mic_Cursor     : Cursor;
   Out_Cursor     : Cursor;
   Divide         : Natural := 98;  --  the speaker's 2 * I2SDIV + ODD

   function Microphone_Open return Boolean is (Mic_On);
   function Speaker_Open return Boolean is (Out_On);

   function SYSCLK return Natural is
     (Natural (Keel.Clock.STM32G4.Sys_Frequency));

   --  The divider nearest Clock / Want, as 2 * I2SDIV + ODD
   function Nearest (Clock, Want : Natural) return Natural is
     ((Clock + Want / 2) / Want);

   function Sample_Rate return Natural is
     ((SYSCLK + 16 * Divide) / (32 * Divide));

   --  With MCKOE off and 16-bit channels, CK = I2SxCLK / N and
   --  Fs = CK / 32 (RM0440 42.7.4): N = 2 * I2SDIV + ODD, I2SDIV
   --  from 2 to 255
   procedure Set_Clock (R : in out SPI_Peripheral; N : Natural) is
   begin
      R.I2SPR := (I2SDIV => I2SPR_I2SDIV_Field (N / 2), ODD => N mod 2 = 1,
                  MCKOE => False, others => <>);
   end Set_Clock;

   --  I2S2 and I2S3 clocked from SYSCLK (I2S23SEL = 00, 7.4.26),
   --  SPI2 and SPI3 on (APB1ENR1 bits 14 and 15, 7.4.15), read back
   procedure Enable_Blocks is
   begin
      RCC_Periph.RCC_CCIPR.I2S23SEL := B_0x0;
      RCC_Periph.RCC_APB1ENR1 :=
        (RCC_Periph.RCC_APB1ENR1 with delta
           SPI2EN => B_0x1, SPI3EN => B_0x1);
      declare
         Back : constant RCC_APB1ENR1_Register :=
           RCC_Periph.RCC_APB1ENR1
           with Unreferenced;
      begin
         null;
      end;
      if not DMA.Is_Enabled then
         DMA.Enable;
      end if;
   end Enable_Blocks;

   procedure Open_Microphone (Stat : out Status) is
      N    : constant Natural := Nearest (SYSCLK, PDM_Clock (48_000));
      Ring : Region;
   begin
      if N not in 4 .. 511
        or else SYSCLK / N not in 1_000_000 .. 3_250_000
      then
         Stat := Not_Supported;
         return;
      end if;
      Reserve (B, 13, I2S2_AF, Stat);
      if Stat = Ok then
         Reserve (B, 15, I2S2_AF, Stat);
      end if;
      if Stat /= Ok then
         return;
      end if;
      Enable_Blocks;
      DMA.Claim (Mic_Channel, Stat);
      if Stat /= Ok then
         return;
      end if;
      --  Master receive, Philips, 16-bit data in 16-bit channels; the
      --  receiver reads SD as CK rises (42.7.3), the bit a mic with
      --  its select pin low drives while CK is low
      Mic.I2SCFGR := (I2SMOD => True, I2SCFG => 2#11#, I2SSTD => 0,
                      CKPOL => False, DATLEN => 0, CHLEN => False,
                      others => <>);
      Set_Clock (Mic, N);
      Mic.CR2 := (RXDMAEN => True, others => <>);

      Mic_Buffers.Lend (Mic_Ring, Ring);
      DMA.Start
        (Mic_Channel,
         (From     => Register (Mic.DR'Address),
          To       => Ring,
          Size     => Half_Word,
          Count    => Mic_Halfwords,
          Paced_By => SPI2_RX,
          Circular => True,
          Halves   => True,
          others   => <>),
         Stat);
      if Stat /= Ok then
         return;
      end if;
      Mic_Cursor := (others => <>);
      Mic.I2SCFGR.I2SE := True;
      Mic_On := True;
   end Open_Microphone;

   function Heard return Boolean is
     (Ready (Mic_Cursor, DMA.Rounds (Mic_Channel)));

   --  Two halfwords make a word, the first in at the top
   procedure Listen (Bits : out PDM_Half; Whole : out Boolean) is
      First : Natural;
   begin
      Catch_Up (Mic_Cursor, DMA.Rounds (Mic_Channel));
      First :=
        Natural (Half_Of (Mic_Cursor.Next)) * 2 * PDM_Half'Length;
      for I in Bits'Range loop
         Bits (I) :=
           Bits_32 (Mic_Buffers.Peek (Mic_Ring, First + 2 * I)) * 2**16
           + Bits_32 (Mic_Buffers.Peek (Mic_Ring, First + 2 * I + 1));
      end loop;
      Finish (Mic_Cursor, DMA.Rounds (Mic_Channel), Whole);
   end Listen;

   function Microphone_Lost return Natural is (Mic_Cursor.Lost);
   function Microphone_Halves return Natural is (Mic_Cursor.Next);

   procedure Open_Speaker (Stat : out Status) is
      N    : constant Natural := Nearest (SYSCLK, Bit_Clock (48_000));
      Ring : Region;
   begin
      if N not in 4 .. 511 then
         Stat := Not_Supported;
         return;
      end if;
      Reserve (C, 10, I2S3_AF, Stat);
      if Stat = Ok then
         Reserve (A, 4, I2S3_AF, Stat);
      end if;
      if Stat = Ok then
         Reserve (C, 12, I2S3_AF, Stat);
      end if;
      if Stat /= Ok then
         return;
      end if;
      Enable_Blocks;
      DMA.Claim (Out_Channel, Stat);
      if Stat /= Ok then
         return;
      end if;
      --  Master transmit, Philips, 16-bit data in 16-bit channels
      Amp.I2SCFGR := (I2SMOD => True, I2SCFG => 2#10#, I2SSTD => 0,
                      CKPOL => False, DATLEN => 0, CHLEN => False,
                      others => <>);
      Set_Clock (Amp, N);
      Divide := N;
      Amp.CR2 := (TXDMAEN => True, others => <>);

      Out_Buffers.Fill (Out_Ring, 0);
      Out_Buffers.Lend (Out_Ring, Ring);
      DMA.Start
        (Out_Channel,
         (From     => Ring,
          To       => Register (Amp.DR'Address),
          Size     => Half_Word,
          Count    => Out_Halfwords,
          Paced_By => SPI3_TX,
          Circular => True,
          Halves   => True,
          others   => <>),
         Stat);
      if Stat /= Ok then
         return;
      end if;
      Out_Cursor := (others => <>);
      Amp.I2SCFGR.I2SE := True;
      Out_On := True;
   end Open_Speaker;

   function Wants return Boolean is
     (Ready (Out_Cursor, DMA.Rounds (Out_Channel)));

   --  Each frame goes out as two halfwords, left first
   procedure Play (Frames : Frame_Half; Whole : out Boolean) is
      First : Natural;
   begin
      Catch_Up (Out_Cursor, DMA.Rounds (Out_Channel));
      First :=
        Natural (Half_Of (Out_Cursor.Next)) * 2 * Frame_Half'Length;
      for I in Frames'Range loop
         Out_Buffers.Poke
           (Out_Ring, First + 2 * I,
            Unsigned_16 (Frames (I) / 2**16));
         Out_Buffers.Poke
           (Out_Ring, First + 2 * I + 1,
            Unsigned_16 (Frames (I) mod 2**16));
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

   --  kHz to three places: "3.061"
   function MHz (Hz : Natural) return String is
      K : constant Natural := (Hz + 500) / 1_000;
      F : constant String := Image (1_000 + K mod 1_000);
   begin
      return Image (K / 1_000) & "." & F (F'First + 1 .. F'Last);
   end MHz;

   function Microphone_Name return String is
     ("PDM " & MHz (SYSCLK / Nearest (SYSCLK, PDM_Clock (48_000)))
      & " MHz on PB13/PB15, I2S2, DMA"
      & Natural'Image (Natural (Mic_Channel)));

   function Speaker_Name return String is
     ("I2S" & Natural'Image (Sample_Rate)
      & " Hz on PC10/PA4/PC12, I2S3, DMA"
      & Natural'Image (Natural (Out_Channel)));
end Keel.Audio.STM32G4;
