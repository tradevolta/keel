--  SPDX-License-Identifier: Apache-2.0
--  Keel.Bus.I2C on the RP2350: its two DW_apb_i2c controllers
--  (datasheet 12.2), driven by interrupt. A transfer loads the
--  controller's commands into a buffer; the handler feeds them to
--  the 16-entry transmit FIFO as it empties, takes bytes out of the
--  receive FIFO as they come, and ends the transfer at the STOP.
--  The caller waits for that, or for a deadline. Either controller
--  can instead be a target: it answers at its own address as a
--  register file, for the second Pico in this chapter's project.
with Keel.GPIO.RP2350; use Keel.GPIO.RP2350;
with Keel.Interrupts;
with Keel.Time.Bare;

package Keel.Bus.I2C.RP2350 is
   type Port_Id is (I2C0, I2C1);

   --  I2C0_IRQ and I2C1_IRQ (datasheet 3.2, Table 95)
   function IRQ (P : Port_Id) return Keel.Interrupts.IRQ is
     (if P = I2C0 then 36 else 37);

   --  The pins with the controller as function 3 (datasheet 9.4,
   --  Table 677): I2C0 SDA on GPIO 0, 4, 8 ..., SCL one above; I2C1
   --  two above those
   function Valid_Pins (P : Port_Id; SDA, SCL : Pin_Id) return Boolean is
     (Natural (SCL) = Natural (SDA) + 1
      and then Natural (SDA) mod 4 = (if P = I2C0 then 0 else 2));

   type Controller (Port : Port_Id) is limited private;

   --  Take the pins, put the controller through reset, and set it up
   --  as a controller for Rate from clk_sys with Keel.Bus.I2C's
   --  Solve_DW. The pads get their pull-ups, but the bus needs its
   --  own resistors (12.2.1.3); a STEMMA QT board has them.
   --  Not_Supported: clk_sys is outside Clock_Hz. In_Use: a pin has
   --  another owner.
   procedure Open
     (Bus      : in out Controller;
      SDA, SCL : Pin_Id;
      Rate     : Bus_Rate;
      Result   : out Keel.Status;
      Priority : Keel.Interrupts.Priority := 4)
     with Pre  => Keel.GPIO.RP2350.Is_Enabled
                  and then Keel.Time.Bare.Is_Started
                  and then not Is_Open (Bus)
                  and then Valid_Pins (Bus.Port, SDA, SCL),
          Post => Is_Open (Bus) = (Result = Keel.Ok);

   function Is_Open (Bus : Controller) return Boolean;
   function Timing_Of (Bus : Controller) return DW_Timing
     with Pre => Is_Open (Bus);

   --  Keel.Bus.I2C's Controller_Signature. Each waits for its STOP,
   --  at most twice the transfer's time at the bus rate plus
   --  Stretch_Allowance, then gives up with Timeout. Before a START,
   --  SDA or SCL low is Bus_Stuck: call Recover.
   Stretch_Allowance_Us : constant := 25_000;

   procedure Write
     (Bus  : in out Controller;
      To   : Device_Address;
      Data : Byte_Array;
      Stat : out Status)
     with Pre => Is_Open (Bus) and then Data'Length in 1 .. Max_Transfer;
   procedure Read
     (Bus  : in out Controller;
      From : Device_Address;
      Data : out Byte_Array;
      Stat : out Status)
     with Pre => Is_Open (Bus) and then Data'Length in 1 .. Max_Transfer;
   procedure Write_Read
     (Bus     : in out Controller;
      To      : Device_Address;
      Command : Byte_Array;
      Data    : out Byte_Array;
      Stat    : out Status)
     with Pre => Is_Open (Bus)
                 and then Command'Length in 1 .. Max_Transfer
                 and then Data'Length in 1 .. Max_Transfer
                 and then Command'Length + Data'Length <= Max_Transfer;

   --  The bus clear (Keel.Bus.I2C.Clear): the pins go to SIO and are
   --  driven as open-drain outputs, nine clocks at most and a STOP,
   --  then back to the controller
   procedure Recover
     (Bus    : in out Controller;
      Result : out Clear_Result;
      Clocks : out Natural)
     with Pre => Is_Open (Bus);

   --  Fault injection, for testing Recover: start a read from From
   --  by hand, clock Bits of the first data byte, and stop with SCL
   --  low, as a reset in the middle of a transfer would. If the next
   --  bit is a 0 the target holds SDA low until it gets more clocks.
   procedure Abandon
     (Bus  : in out Controller;
      From : Device_Address;
      Bits : Natural)
     with Pre => Is_Open (Bus) and then Bits in 0 .. 7;

   --  What the bus has done since Open
   type Counts is record
      Transfers : Natural := 0;
      Aborts    : Natural := 0;   --  TX_ABRT: no ACK, arbitration
      Timeouts  : Natural := 0;
      Recovers  : Natural := 0;
      Handler_Runs : Natural := 0;
   end record;
   function Statistics (Bus : Controller) return Counts;

   --  The target: the controller answers at Address as a register
   --  file of 256 bytes. The first byte a controller writes after a
   --  START sets the register pointer; the bytes after it are stored
   --  from there up, and reads are answered from there up.
   procedure Open_Target
     (P        : Port_Id;
      SDA, SCL : Pin_Id;
      Address  : Device_Address;
      Result   : out Keel.Status;
      Priority : Keel.Interrupts.Priority := 4)
     with Pre => Keel.GPIO.RP2350.Is_Enabled
                 and then Valid_Pins (P, SDA, SCL);

   --  The target's registers, as the program sees them
   function Peek (P : Port_Id; Reg : Byte) return Byte;
   procedure Poke (P : Port_Id; Reg : Byte; Value : Byte);
   --  How many bytes the target has received and sent
   function Target_Traffic (P : Port_Id) return Natural;
private
   type Controller (Port : Port_Id) is limited null record;
end Keel.Bus.I2C.RP2350;
