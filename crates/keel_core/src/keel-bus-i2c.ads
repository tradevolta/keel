--  SPDX-License-Identifier: Apache-2.0
--  Keel.Bus.I2C: the two-wire bus, the portable part. Addresses, the
--  bus's results, the three speeds with the I2C-bus specification's
--  timing limits, the two chips' clock settings with proved solvers,
--  the signature a device driver is written against, and the bus
--  clear that frees a target stuck in the middle of a byte. The chip
--  packages, Keel.Bus.I2C.RP2350 (DW_apb_i2c) and
--  Keel.Bus.I2C.STM32G4 (I2C1), drive the hardware.
with Interfaces;

package Keel.Bus.I2C
  with Pure, SPARK_Mode
is
   use type Interfaces.Unsigned_8;
   subtype Byte is Interfaces.Unsigned_8;
   type Byte_Array is array (Natural range <>) of Byte;

   --  A 7-bit address. 0x00 to 0x07 and 0x78 to 0x7F are reserved
   --  (UM10204, 3.1.12, Table 4): a device never has one.
   type Address is range 0 .. 16#7F#;
   subtype Device_Address is Address range 16#08# .. 16#77#;

   --  The first byte of a transfer: the address, then R/W, 1 to read
   function Address_Byte (A : Address; Read : Boolean) return Byte is
     (Byte (A) * 2 + (if Read then 1 else 0));

   --  What a transfer can come back with.
   --  No_Device: nothing acknowledged the address.
   --  Refused: the device acknowledged its address, then not a byte.
   --  Lost_Arbitration: another controller took the bus.
   --  Bus_Stuck: SDA or SCL was low when the bus should be idle.
   --  Timeout: the transfer didn't end in time; a target stretched
   --  SCL too long, or the controller hung.
   type Status is
     (Ok, No_Device, Refused, Lost_Arbitration, Bus_Stuck, Timeout);

   --  The three speeds and their fastest SCL (UM10204, Table 10)
   type Speed is (Standard, Fast, Fast_Plus);
   subtype Bus_Rate is Positive range 10_000 .. 1_000_000;
   function Speed_For (Rate : Bus_Rate) return Speed is
     (if Rate <= 100_000 then Standard
      elsif Rate <= 400_000 then Fast
      else Fast_Plus);

   --  The specification's limits that the clock settings depend on,
   --  in nanoseconds: the shortest SCL low and high, the longest
   --  rise and fall, the shortest data set-up, and the longest spike
   --  a Fast-mode input must ignore (UM10204, Table 10; RM0440 Rev 9,
   --  Tables 356 and 358)
   type Limits is record
      Low_Min    : Positive;
      High_Min   : Positive;
      Rise_Max   : Positive;
      Fall_Max   : Positive;
      Setup_Min  : Positive;
      Spike_Max  : Positive;
   end record;

   Spec : constant array (Speed) of Limits :=
     [Standard  => (4_700, 4_000, 1_000, 300, 250, 50),
      Fast      => (1_300,   600,   300, 300, 100, 50),
      Fast_Plus => (  500,   260,   120, 120,  50, 50)];

   subtype Clock_Hz is Positive range 1_000_000 .. 500_000_000;

   --  Clock cycles in Ns nanoseconds, rounded up
   function Cycles (Clock : Clock_Hz; Ns : Natural) return Natural is
     (Natural ((Long_Long_Integer (Clock) * Long_Long_Integer (Ns)
                + 999_999_999) / 1_000_000_000))
     with Pre => Ns <= 100_000;

   --  Clock cycles in one period of Rate, rounded up: a period at
   --  least that long keeps SCL at or below Rate
   function Period (Clock : Clock_Hz; Rate : Bus_Rate) return Positive
   is ((Clock + Rate - 1) / Rate);

   --  RP2350, DW_apb_i2c (datasheet 12.2.14): SCL is low for LCNT + 1
   --  cycles of clk_sys and high for HCNT + SPKLEN + 7. LCNT must be
   --  above SPKLEN + 7 and HCNT above SPKLEN + 5 (12.2.14.1). SPKLEN
   --  is the longest spike filtered out, 1 or more (Table 1146), and
   --  Hold, IC_SDA_TX_HOLD, at most the low time less 2 (Table 1137).
   subtype Count_16 is Natural range 0 .. 65_535;
   type DW_Timing is record
      Mode   : Speed               := Standard;
      LCNT   : Count_16            := 16;
      HCNT   : Count_16            := 16;
      SPKLEN : Positive range 1 .. 255 := 1;
      Hold   : Count_16            := 1;
   end record;

   function DW_Low (T : DW_Timing) return Positive is (T.LCNT + 1);
   function DW_High (T : DW_Timing) return Positive is
     (T.HCNT + T.SPKLEN + 7);

   --  T meets the hardware's rules and the specification's limits
   --  for Rate, from clk_sys at Clock, and keeps SCL at or below Rate
   function DW_Valid
     (Clock : Clock_Hz; Rate : Bus_Rate; T : DW_Timing) return Boolean
   is (T.Mode = Speed_For (Rate)
       and then T.LCNT > T.SPKLEN + 7
       and then T.HCNT > T.SPKLEN + 5
       and then T.SPKLEN >= Cycles (Clock, Spec (T.Mode).Spike_Max)
       and then DW_Low (T) >= Cycles (Clock, Spec (T.Mode).Low_Min)
       and then T.HCNT + 1 >= Cycles (Clock, Spec (T.Mode).High_Min)
       and then DW_Low (T) + DW_High (T) >= Period (Clock, Rate)
       and then T.Hold >= Cycles (Clock, Spec (T.Mode).Fall_Max)
       and then T.Hold <= DW_Low (T) - 2);

   --  The DW_apb_i2c settings for Rate: low for three fifths of the
   --  period, or the specification's minimum if that is longer, high
   --  for the rest
   function Solve_DW
     (Clock : Clock_Hz; Rate : Bus_Rate) return DW_Timing
     with Post => DW_Valid (Clock, Rate, Solve_DW'Result);

   --  STM32G4, I2C_TIMINGR (RM0440 Rev 9, 39.4.5 and 39.9.5): a tick
   --  is PRESC + 1 cycles of I2CCLK; SCL is low for SCLL + 1 ticks
   --  and high for SCLH + 1, plus the time the peripheral takes to
   --  see each edge, at least 4 cycles in all (39.4.10, notes to
   --  Table 360). SDADEL ticks delay the data after SCL falls, and
   --  SCLDEL + 1 ticks hold SCL low after the data changes.
   subtype Nibble is Natural range 0 .. 15;
   subtype Count_8 is Natural range 0 .. 255;
   type ST_Timing is record
      PRESC  : Nibble  := 0;
      SCLDEL : Nibble  := 0;
      SDADEL : Nibble  := 0;
      SCLH   : Count_8 := 0;
      SCLL   : Count_8 := 0;
   end record;

   function Tick (T : ST_Timing) return Positive is (T.PRESC + 1);
   function ST_Low (T : ST_Timing) return Positive is
     ((T.SCLL + 1) * Tick (T));
   function ST_High (T : ST_Timing) return Positive is
     ((T.SCLH + 1) * Tick (T));

   --  T keeps SCL at or below Rate even with the fastest edges, meets
   --  the specification's low and high times, and the two delays
   --  bridge the slowest fall and rise (RM0440 Rev 9, 39.4.5, with
   --  no digital filter and the analog filter's delay taken as 0)
   function ST_Valid
     (Clock : Clock_Hz; Rate : Bus_Rate; T : ST_Timing) return Boolean
   is (ST_Low (T) >= Cycles (Clock, Spec (Speed_For (Rate)).Low_Min)
       and then ST_High (T)
                >= Cycles (Clock, Spec (Speed_For (Rate)).High_Min)
       and then ST_Low (T) + ST_High (T) + 4 >= Period (Clock, Rate)
       and then (T.SCLDEL + 1) * Tick (T)
                >= Cycles (Clock, Spec (Speed_For (Rate)).Rise_Max
                                  + Spec (Speed_For (Rate)).Setup_Min)
       and then T.SDADEL * Tick (T) + 3
                >= Cycles (Clock, Spec (Speed_For (Rate)).Fall_Max));

   --  The I2C_TIMINGR fields for Rate from I2CCLK at Clock, with the
   --  smallest prescaler that fits. Found is False if none does.
   procedure Solve_ST
     (Clock : Clock_Hz; Rate : Bus_Rate; T : out ST_Timing;
      Found : out Boolean)
     with Post => (if Found then ST_Valid (Clock, Rate, T));

   --  What a device driver needs from a bus. Write sends Data to To.
   --  Read fills Data from From. Write_Read sends Command, then a
   --  repeated START, then reads Data, with no STOP between: a
   --  register read. Each starts with a START and ends with a STOP,
   --  and Data and Command hold 1 to 255 bytes.
   Max_Transfer : constant := 255;

   generic
      type Controller (<>) is limited private;
      with procedure Write
        (Bus  : in out Controller;
         To   : Device_Address;
         Data : Byte_Array;
         Stat : out Status);
      with procedure Read
        (Bus  : in out Controller;
         From : Device_Address;
         Data : out Byte_Array;
         Stat : out Status);
      with procedure Write_Read
        (Bus     : in out Controller;
         To      : Device_Address;
         Command : Byte_Array;
         Data    : out Byte_Array;
         Stat    : out Status);
   package Controller_Signature is
      pragma Warnings (Off, Write);
      pragma Warnings (Off, Read);
      pragma Warnings (Off, Write_Read);
   end Controller_Signature;

   --  The bus clear (UM10204, 3.1.16): what the nine clocks found
   type Clear_Result is
     (Was_Idle,      --  SDA and SCL were high: a STOP, no clocks
      Recovered,     --  SDA came back high within nine clocks
      SDA_Stuck,     --  SDA still low after nine clocks
      SCL_Stuck);    --  SCL low and not released: nothing to do
end Keel.Bus.I2C;
