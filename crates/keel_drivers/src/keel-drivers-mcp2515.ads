--  SPDX-License-Identifier: Apache-2.0
--  Keel.Drivers.MCP2515: Microchip's stand-alone CAN controller, on
--  SPI (data sheet DS20001801K). Three transmit buffers; two receive
--  buffers with the filters off, so they take every frame, and a
--  full RXB0 rolls over into RXB1; the error counters and flags.
--  Polled through the chip's own instructions (section 12): READ
--  STATUS says what is waiting, so the INT pin, low while a frame
--  is, is a convenience for the board, not a need.
with Keel.Bus.CAN;  use Keel.Bus.CAN;
with Keel.Bus.SPI;
with Keel.Time;

generic
   with package Link is new Keel.Bus.SPI.Device_Signature (<>);
   with package Timer is new Keel.Time.Clock_Signature (<>);
package Keel.Drivers.MCP2515
  with SPARK_Mode
is
   subtype Byte_Array is Keel.Bus.SPI.Byte_Array;

   --  SPI modes 0,0 and 1,1, and a clock of at most 10 MHz (12.0,
   --  Table 13-6)
   Chip_Settings : constant Keel.Bus.SPI.Settings :=
     (Mode => 0, Max_Rate => 10_000_000);

   --  The instructions (Table 12-1)
   RESET_Code       : constant := 16#C0#;
   READ_Code        : constant := 16#03#;
   WRITE_Code       : constant := 16#02#;
   READ_RX_Code     : constant := 16#90#;  --  + 4 for RXB1
   LOAD_TX_Code     : constant := 16#40#;  --  + 2 x buffer
   RTS_Code         : constant := 16#80#;  --  + 2 ** buffer
   READ_STATUS_Code : constant := 16#A0#;
   BIT_MODIFY_Code  : constant := 16#05#;

   --  The registers it uses (Table 11-1)
   CANSTAT  : constant := 16#0E#;
   CANCTRL  : constant := 16#0F#;
   TEC_Reg  : constant := 16#1C#;   --  REC follows at 1Dh
   CNF3     : constant := 16#28#;   --  CNF2, CNF1, CANINTE follow
   CANINTF  : constant := 16#2C#;
   EFLG     : constant := 16#2D#;
   RXB0CTRL : constant := 16#60#;
   RXB1CTRL : constant := 16#70#;

   --  CANCTRL.REQOP and CANSTAT.OPMOD, bits 7 to 5 (Register 10-1)
   function Mode_Code (M : Mode) return Byte is
     (case M is
         when Normal      => 2#000_00000#,
         when Loopback    => 2#010_00000#,
         when Listen_Only => 2#011_00000#);
   Configuration_Code : constant Byte := 2#100_00000#;

   --  CNF1 to CNF3 for T (Registers 5-1 to 5-3): CNF1 is SJW - 1 in
   --  bits 7 and 6, BRP below; CNF2 has BTLMODE set, so PS2 comes
   --  from CNF3, one sample, PHSEG1 - 1 in bits 5 to 3, PRSEG - 1
   --  below; CNF3 holds PHSEG2 - 1
   type Config_Bytes is record
      CNF1, CNF2, CNF3 : Byte := 0;
   end record;

   function Config_Of (T : Bit_Timing) return Config_Bytes is
     ((CNF1 => Byte ((T.SJW - 1) * 64 + (T.Prescaler / 2 - 1)),
       CNF2 => Byte (16#80# + (T.Phase1 - 1) * 8 + (T.Prop - 1)),
       CNF3 => Byte (T.Phase2 - 1)))
     with Pre => Valid (MCP2515_Limits, T);

   --  The identifier in four registers, SIDH, SIDL, EID8 and EID0
   --  (Registers 3-3 to 3-6): SIDH and the top of SIDL hold the
   --  standard identifier, or an extended one's top 11 bits; bit 3
   --  of SIDL, EXIDE, marks an extended one, whose low 18 bits are
   --  in SIDL bits 1 and 0, EID8 and EID0
   type Id_Bytes is array (0 .. 3) of Byte;
   EXIDE : constant := 16#08#;

   function Pack_Id (Id : Identifier) return Id_Bytes is
     (case Id.Kind is
         when Standard_Format =>
           [Byte (Id.Base / 8), Byte (Id.Base mod 8 * 32), 0, 0],
         when Extended_Format =>
           [Byte (Id.Full / 2**21),
            Byte (Id.Full / 2**18 mod 8 * 32 + EXIDE
                  + Id.Full mod 2**18 / 2**16),
            Byte (Id.Full / 256 mod 256),
            Byte (Id.Full mod 256)]);

   --  SIDH and the top three bits of SIDL
   function Top_Bits (B : Id_Bytes) return Natural is
     (Natural (B (0)) * 8 + Natural (B (1)) / 32);

   function Unpack_Id (B : Id_Bytes) return Identifier is
     (if Natural (B (1)) / EXIDE mod 2 = 0
      then Std (Standard_Id (Top_Bits (B)))
      else Ext (Extended_Id
                  (Top_Bits (B) * 2**18 + Natural (B (1)) mod 4 * 2**16
                   + Natural (B (2)) * 256 + Natural (B (3)))));

   procedure Id_Round_Trip (Id : Identifier)
     with Ghost, Global => null,
          Post => Unpack_Id (Pack_Id (Id)) = Id;

   --  A buffer as LOAD TX BUFFER writes it and READ RX BUFFER reads
   --  it: the identifier, the DLC register, eight data bytes
   subtype Buffer_Bytes is Byte_Array (0 .. 12);

   --  TXBnDLC has RTR in bit 6 (Register 3-7)
   function TX_Image (F : Frame) return Buffer_Bytes;

   --  In a receive buffer a standard frame's RTR is SRR, bit 4 of
   --  RXBnSIDL (Register 4-5); an extended frame's is bit 6 of
   --  RXBnDLC (Register 4-8). A DLC above 8 means 8 bytes.
   SRR_Bit : constant := 16#10#;
   RTR_Bit : constant := 16#40#;
   function From_RX_Image (B : Buffer_Bytes) return Frame
     with Post => Clean (From_RX_Image'Result);

   type Chip is limited private
     with Default_Initial_Condition => not Started (Chip);

   function Started (C : Chip) return Boolean;
   function Timing_Of (C : Chip) return Bit_Timing
     with Pre => Started (C);
   function Mode_Of (C : Chip) return Mode
     with Pre => Started (C);

   --  Reset the chip, check that it came up in Configuration mode,
   --  set the bit timing for Rate from its crystal, open both
   --  receive buffers to every frame with rollover, let INT follow
   --  them, and request Run. In_Use: another device held the bus.
   --  Not_Supported: no exact timing. Timeout: the chip never
   --  showed Configuration mode, or then Run: it isn't there, or
   --  isn't powered.
   procedure Start
     (C       : in out Chip;
      D       : in out Link.Device;
      Crystal : Clock_Hz;
      Rate    : Bit_Rate;
      Run     : Mode;
      Stat    : out Keel.Status)
     with Post => Started (C) = (Stat = Keel.Ok)
                  and then (if Started (C)
                            then Mode_Of (C) = Run
                                 and then Valid (MCP2515_Limits,
                                                 Timing_Of (C)));

   --  Load F into the first free transmit buffer and request it.
   --  Full: all three are waiting. Off_Bus: EFLG.TXBO is set; the
   --  chip comes back by itself after 128 x 11 recessive bits (6.7).
   procedure Send
     (C    : in out Chip;
      D    : in out Link.Device;
      F    : Frame;
      Stat : out Keel.Bus.CAN.Status)
     with Pre => Started (C) and then Sendable (F.Id);

   --  The frame in RXB0, else in RXB1, if one is waiting; reading it
   --  with READ RX BUFFER clears its flag (12.4)
   procedure Receive
     (C   : in out Chip;
      D   : in out Link.Device;
      F   : out Frame;
      Got : out Boolean)
     with Pre  => Started (C),
          Post => Started (C) and then (if Got then Clean (F));

   --  TEC, REC and EFLG (Register 6-1): TXBO is bus-off, TXEP or
   --  RXEP error passive, EWARN a count at 96 or more. A receive
   --  overrun is counted and its flag cleared.
   procedure Check
     (C : in out Chip;
      D : in out Link.Device;
      H : out Health)
     with Pre => Started (C), Post => Started (C);

   --  Frames lost because both receive buffers were full; frames
   --  loaded and requested; frames read
   function Overruns (C : Chip) return Natural;
   function Sent (C : Chip) return Natural;
   function Received (C : Chip) return Natural;
private
   type Chip is limited record
      Is_Started : Boolean    := False;
      Timing     : Bit_Timing := (others => <>);
      Running    : Mode       := Normal;
      Lost       : Natural    := 0;
      Sent       : Natural    := 0;
      Received   : Natural    := 0;
   end record;

   function Started (C : Chip) return Boolean is (C.Is_Started);
   function Timing_Of (C : Chip) return Bit_Timing is (C.Timing);
   function Mode_Of (C : Chip) return Mode is (C.Running);
   function Overruns (C : Chip) return Natural is (C.Lost);
   function Sent (C : Chip) return Natural is (C.Sent);
   function Received (C : Chip) return Natural is (C.Received);
end Keel.Drivers.MCP2515;
