--  SPDX-License-Identifier: Apache-2.0
--  Keel.Bus.CAN on the STM32G4: FDCAN1, classic CAN, on PA11 (RX)
--  and PA12 (TX), alternate function 9, pins 14 and 12 of CN10 on
--  the NUCLEO-G474RE (UM2505, Table 16). Its kernel clock is the
--  HSE, the board's 24 MHz crystal (UM2505, 7.5.1), not PCLK1: a
--  bit rate wants a crystal's accuracy, and Keel's SYSCLK comes from
--  HSI16. No filters, so every frame lands in Rx FIFO 0; sends go
--  through the Tx FIFO, in order. Polled.
with Keel.Time.Bare;

package Keel.Bus.CAN.STM32G4 is
   type Port_Id is (FDCAN1);

   type Controller (Port : Port_Id) is limited private;

   HSE_Hz : constant := 24_000_000;

   --  Start the HSE and FDCAN1's clock from it, take PA11 and PA12,
   --  and set the nominal bit timing for Rate with Solve. Run as
   --  Loopback is the internal loop-back mode, the pins left alone;
   --  with Show_On_Pin it is the external one, the frames driven on
   --  PA12 too (RM0440 Rev 9, 44.3.4). Not_Supported: no exact
   --  timing, or PCLK1 slower than the HSE (44.3.3). Timeout: the
   --  HSE didn't start. In_Use: a pin has another owner.
   procedure Open
     (Bus         : in out Controller;
      Rate        : Bit_Rate;
      Run         : Mode;
      Result      : out Keel.Status;
      Show_On_Pin : Boolean := False)
     with Pre  => Keel.Time.Bare.Is_Started and then not Is_Open (Bus),
          Post => Is_Open (Bus) = (Result = Keel.Ok);

   function Is_Open (Bus : Controller) return Boolean;

   --  Off the bus, in initialization (INIT), until the next Open,
   --  which may choose another rate or mode
   procedure Close (Bus : in out Controller)
     with Pre => Is_Open (Bus), Post => not Is_Open (Bus);
   function Timing_Of (Bus : Controller) return Bit_Timing
     with Pre => Is_Open (Bus);
   function Mode_Of (Bus : Controller) return Mode
     with Pre => Is_Open (Bus);

   --  The operations of Keel.Bus.CAN.Controller_Signature. Send puts
   --  F in the Tx FIFO: Full if its three elements wait, Off_Bus if
   --  PSR.BO is set. Receive takes the oldest frame in Rx FIFO 0.
   --  Check reads ECR and PSR; the FDCAN's REC counts to 127, and
   --  RP says it has reached 128, which REC then shows. Restart
   --  clears INIT after bus-off, which the FDCAN set: only then does
   --  it count the recessive bits that bring it back (44.4.13).
   procedure Send (Bus : in out Controller; F : Frame; Stat : out Status)
     with Pre => Is_Open (Bus) and then Sendable (F.Id);
   procedure Receive
     (Bus : in out Controller; F : out Frame; Got : out Boolean)
     with Pre => Is_Open (Bus), Post => (if Got then Clean (F));
   procedure Check (Bus : in out Controller; H : out Health)
     with Pre => Is_Open (Bus);
   procedure Restart (Bus : in out Controller)
     with Pre => Is_Open (Bus);

   --  PSR.LEC, the last protocol error (44.4.13); reading PSR sets
   --  it to No_Change, so Check keeps the last one it saw
   type Protocol_Error is
     (None, Stuff, Form, Ack, Bit1, Bit0, CRC, No_Change);
   function Last_Error (Bus : Controller) return Protocol_Error;

   --  Frames sent and received, Rx FIFO 0 overflows, restarts
   function Sent (Bus : Controller) return Natural;
   function Received (Bus : Controller) return Natural;
   function Lost (Bus : Controller) return Natural;
   function Restarts (Bus : Controller) return Natural;
private
   type Controller (Port : Port_Id) is limited null record;
end Keel.Bus.CAN.STM32G4;
