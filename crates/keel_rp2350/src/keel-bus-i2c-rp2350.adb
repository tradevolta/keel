--  SPDX-License-Identifier: Apache-2.0
with Keel.Bus.I2C.Clear;
with Keel.Clock.RP2350;
with Keel.Cortex_M;
with RP2350_SVD.Atomic;
with RP2350_SVD.I2C0;       use RP2350_SVD.I2C0;
with RP2350_SVD.I2C_Blocks;
with RP2350_SVD.RESETS;     use RP2350_SVD.RESETS;
with RP2350_SVD.SIO_Pins;

package body Keel.Bus.I2C.RP2350 is
   use type Keel.Time.Time;

   package Reset_Bits is new RP2350_SVD.Atomic (RESET_Register);

   I2C_Function : constant Function_Number := 3;
   SIO_Function : constant Function_Number := 5;

   function Regs (P : Port_Id) return RP2350_SVD.I2C_Blocks.Block_Access
   is (RP2350_SVD.I2C_Blocks.Blocks (Port_Id'Pos (P)));

   type Role is (Closed, Controlling, Target);

   --  One controller's state, shared with its handler. A command is
   --  a byte to write (Out_Data) or a byte to read; Next is the next
   --  one to put in the FIFO, Got the bytes received so far.
   type Port_State is record
      Mode     : Role := Closed;
      SDA, SCL : Pin_Id := 0;
      Clock    : Clock_Hz := 150_000_000;
      Rate     : Bus_Rate := 100_000;
      Timing   : DW_Timing;
      Aimed    : Natural := 16#55#;   --  IC_TAR's reset value
      Out_Data : Byte_Array (0 .. Max_Transfer - 1) := [others => 0];
      In_Data  : Byte_Array (0 .. Max_Transfer - 1) := [others => 0];
      Out_N    : Natural := 0;
      In_N     : Natural := 0;
      Next     : Natural := 0;
      Got      : Natural := 0;
      Busy     : Boolean := False;
      Result   : Status := Ok;
      Stats    : Counts;
      --  The target's register file
      Memory   : Byte_Array (0 .. 255) := [others => 0];
      Pointer  : Natural := 0;
      Traffic  : Natural := 0;
   end record;

   State : array (Port_Id) of Port_State
     with Volatile;

   function Is_Open (Bus : Controller) return Boolean is
     (State (Bus.Port).Mode = Controlling);
   function Timing_Of (Bus : Controller) return DW_Timing is
     (State (Bus.Port).Timing);
   function Statistics (Bus : Controller) return Counts is
     (State (Bus.Port).Stats);

   --  Reading a clear register clears its interrupt
   procedure Clear_All (P : Port_Id) is
      Ignore : constant IC_CLR_INTR_Register := Regs (P).IC_CLR_INTR
        with Unreferenced;
   begin
      null;
   end Clear_All;

   --  The interrupts a transfer uses. The field values name the
   --  mask: ENABLED masks an interrupt, DISABLED lets it through
   --  (datasheet 12.2.17, IC_INTR_MASK).
   Nothing : constant IC_INTR_MASK_Register :=
     (M_RX_UNDER => ENABLED, M_RX_OVER => ENABLED, M_RX_FULL => ENABLED,
      M_TX_OVER => ENABLED, M_TX_EMPTY => ENABLED, M_RD_REQ => ENABLED,
      M_TX_ABRT => ENABLED, M_RX_DONE => ENABLED, M_ACTIVITY => ENABLED,
      M_STOP_DET => ENABLED, M_START_DET => ENABLED,
      M_GEN_CALL => ENABLED, M_RESTART_DET => ENABLED, others => <>);

   ----------------
   -- Controller --
   ----------------

   --  The handler, as a controller: take what arrived, feed the
   --  FIFO, and end the transfer at its STOP
   procedure Serve_Controller (P : Port_Id) is
      R     : I2C0_Peripheral renames Regs (P).all;
      S     : Port_State renames State (P);
      Total : constant Natural := S.Out_N + S.In_N;
      Raw   : constant IC_RAW_INTR_STAT_Register := R.IC_RAW_INTR_STAT;
   begin
      --  An abort: the address or a byte went unacknowledged, or the
      --  bus went to another controller (Table 1138). The controller
      --  flushes its FIFO and sends a STOP, which ends the transfer.
      if Raw.TX_ABRT = ACTIVE then
         declare
            Why : constant IC_TX_ABRT_SOURCE_Register :=
              R.IC_TX_ABRT_SOURCE;
            Ignore : constant IC_CLR_TX_ABRT_Register := R.IC_CLR_TX_ABRT
              with Unreferenced;
         begin
            S.Result :=
              (if Why.ARB_LOST = ABRT_LOST_GENERATED then Lost_Arbitration
               elsif Why.ABRT_7B_ADDR_NOACK = ACTIVE then No_Device
               elsif Why.ABRT_TXDATA_NOACK = ABRT_TXDATA_NOACK_GENERATED
               then Refused
               else Timeout);
            S.Stats.Aborts := S.Stats.Aborts + 1;
            S.Next := Total;
            R.IC_INTR_MASK.M_TX_EMPTY := ENABLED;
         end;
      end if;

      while R.IC_STATUS.RFNE = NOT_EMPTY and then S.Got < S.In_N loop
         S.In_Data (S.Got) := Byte (R.IC_DATA_CMD.DAT);
         S.Got := S.Got + 1;
      end loop;

      --  Commands: the writes, then a read for each byte wanted. A
      --  RESTART turns the bus round; the last command carries the
      --  STOP (12.2.7.1).
      while S.Next < Total and then R.IC_STATUS.TFNF = NOT_FULL loop
         declare
            K    : constant Natural := S.Next;
            Last : constant IC_DATA_CMD_STOP_Field :=
              (if K = Total - 1 then ENABLE else DISABLE);
         begin
            if K < S.Out_N then
               R.IC_DATA_CMD :=
                 (DAT => IC_DATA_CMD_DAT_Field (S.Out_Data (K)),
                  CMD => WRITE, STOP => Last, others => <>);
            else
               R.IC_DATA_CMD :=
                 (CMD     => READ,
                  RESTART => (if K = S.Out_N and then S.Out_N > 0
                              then ENABLE else DISABLE),
                  STOP    => Last, others => <>);
            end if;
            S.Next := K + 1;
         end;
      end loop;
      if S.Next = Total then
         R.IC_INTR_MASK.M_TX_EMPTY := ENABLED;
      end if;

      if Raw.STOP_DET = ACTIVE then
         declare
            Ignore : constant IC_CLR_STOP_DET_Register :=
              R.IC_CLR_STOP_DET with Unreferenced;
         begin
            if S.Result = Ok and then S.Got < S.In_N then
               S.Result := Refused;
            end if;
            R.IC_INTR_MASK := Nothing;
            S.Busy := False;
         end;
      end if;
   end Serve_Controller;

   ------------
   -- Target --
   ------------

   --  The handler, as a target: a byte written is the register
   --  pointer if it is the first after a START (FIRST_DATA_BYTE),
   --  data otherwise; a read request is answered from the pointer
   procedure Serve_Target (P : Port_Id) is
      R : I2C0_Peripheral renames Regs (P).all;
      S : Port_State renames State (P);
   begin
      while R.IC_STATUS.RFNE = NOT_EMPTY loop
         declare
            D : constant IC_DATA_CMD_Register := R.IC_DATA_CMD;
         begin
            if D.FIRST_DATA_BYTE = ACTIVE then
               S.Pointer := Natural (D.DAT);
            else
               S.Memory (S.Pointer) := Byte (D.DAT);
               S.Pointer := (S.Pointer + 1) mod 256;
            end if;
            S.Traffic := S.Traffic + 1;
         end;
      end loop;
      if R.IC_RAW_INTR_STAT.RD_REQ = ACTIVE then
         R.IC_DATA_CMD :=
           (DAT => IC_DATA_CMD_DAT_Field (S.Memory (S.Pointer)),
            others => <>);
         S.Pointer := (S.Pointer + 1) mod 256;
         S.Traffic := S.Traffic + 1;
         declare
            Ignore : constant IC_CLR_RD_REQ_Register := R.IC_CLR_RD_REQ
              with Unreferenced;
         begin
            null;
         end;
      end if;
      if R.IC_RAW_INTR_STAT.TX_ABRT = ACTIVE then
         declare
            Ignore : constant IC_CLR_TX_ABRT_Register := R.IC_CLR_TX_ABRT
              with Unreferenced;
         begin
            null;
         end;
      end if;
   end Serve_Target;

   procedure Service (P : Port_Id) is
   begin
      State (P).Stats.Handler_Runs := State (P).Stats.Handler_Runs + 1;
      case State (P).Mode is
         when Controlling => Serve_Controller (P);
         when Target      => Serve_Target (P);
         when Closed      => Regs (P).IC_INTR_MASK := Nothing;
      end case;
      Keel.Cortex_M.DMB;
   end Service;

   procedure I2C0_Handler
     with Export, Convention => C, External_Name => "keel_isr_36";
   procedure I2C1_Handler
     with Export, Convention => C, External_Name => "keel_isr_37";

   procedure I2C0_Handler is
   begin
      Service (I2C0);
   end I2C0_Handler;

   procedure I2C1_Handler is
   begin
      Service (I2C1);
   end I2C1_Handler;

   ----------
   -- Open --
   ----------

   procedure Reset_Block (P : Port_Id) is
      Bit : constant RESET_I2C_Field :=
        (As_Array => True,
         Arr      => [0 => P = I2C0, 1 => P = I2C1]);
   begin
      Reset_Bits.Set
        (RESETS_Periph.RESET, (Reset_Bits.No_Bits with delta I2C => Bit));
      Reset_Bits.Clear
        (RESETS_Periph.RESET, (Reset_Bits.No_Bits with delta I2C => Bit));
      loop
         exit when RESETS_Periph.RESET_DONE.I2C.Arr (Port_Id'Pos (P));
      end loop;
   end Reset_Block;

   procedure Take_Pins
     (SDA, SCL : Pin_Id; Result : out Keel.Status) is
   begin
      Reserve (SDA, Result, Bias => Keel.GPIO.Pull_Up);
      if Result = Keel.Ok then
         Reserve (SCL, Result, Bias => Keel.GPIO.Pull_Up);
      end if;
      if Result = Keel.Ok then
         Select_Function (SDA, I2C_Function);
         Select_Function (SCL, I2C_Function);
      end if;
   end Take_Pins;

   procedure Open
     (Bus      : in out Controller;
      SDA, SCL : Pin_Id;
      Rate     : Bus_Rate;
      Result   : out Keel.Status;
      Priority : Keel.Interrupts.Priority := 4)
   is
      P   : constant Port_Id := Bus.Port;
      R   : I2C0_Peripheral renames Regs (P).all;
      Sys : constant Keel.Clock.Frequency :=
        Keel.Clock.RP2350.Sys_Frequency;
      T   : DW_Timing;
   begin
      if Sys not in 1_000_000 .. 500_000_000 then
         Result := Keel.Not_Supported;
         return;
      end if;
      T := Solve_DW (Clock_Hz (Sys), Rate);
      Take_Pins (SDA, SCL, Result);
      if Result /= Keel.Ok then
         return;
      end if;
      Reset_Block (P);

      --  Settings only while disabled (12.2.10.3); the standard-mode
      --  counts at 100 kHz and below, since the START and STOP times
      --  come from the counts of the speed in use (12.2.14)
      R.IC_ENABLE := (ENABLE => DISABLED, others => <>);
      R.IC_CON :=
        (MASTER_MODE      => ENABLED,
         SPEED            => (if T.Mode = Keel.Bus.I2C.Standard
                              then RP2350_SVD.I2C0.STANDARD
                              else RP2350_SVD.I2C0.FAST),
         IC_RESTART_EN    => ENABLED,
         IC_SLAVE_DISABLE => SLAVE_DISABLED,
         TX_EMPTY_CTRL    => ENABLED,
         others           => <>);
      if T.Mode = Keel.Bus.I2C.Standard then
         R.IC_SS_SCL_HCNT.IC_SS_SCL_HCNT :=
           IC_SS_SCL_HCNT_IC_SS_SCL_HCNT_Field (T.HCNT);
         R.IC_SS_SCL_LCNT.IC_SS_SCL_LCNT :=
           IC_SS_SCL_LCNT_IC_SS_SCL_LCNT_Field (T.LCNT);
      else
         R.IC_FS_SCL_HCNT.IC_FS_SCL_HCNT :=
           IC_FS_SCL_HCNT_IC_FS_SCL_HCNT_Field (T.HCNT);
         R.IC_FS_SCL_LCNT.IC_FS_SCL_LCNT :=
           IC_FS_SCL_LCNT_IC_FS_SCL_LCNT_Field (T.LCNT);
      end if;
      R.IC_FS_SPKLEN.IC_FS_SPKLEN := IC_FS_SPKLEN_IC_FS_SPKLEN_Field
        (T.SPKLEN);
      R.IC_SDA_HOLD.IC_SDA_TX_HOLD := IC_SDA_HOLD_IC_SDA_TX_HOLD_Field
        (T.Hold);
      --  One byte in the receive FIFO is enough to interrupt; the
      --  transmit FIFO asks for more when it is empty
      R.IC_RX_TL.RX_TL := 0;
      R.IC_TX_TL.TX_TL := 0;
      R.IC_INTR_MASK := Nothing;
      Clear_All (P);
      R.IC_ENABLE := (ENABLE => ENABLED, others => <>);

      State (P) :=
        (Mode => Controlling, SDA => SDA, SCL => SCL,
         Clock => Clock_Hz (Sys), Rate => Rate, Timing => T,
         others => <>);
      Keel.Interrupts.Set_Priority (IRQ (P), Priority);
      Keel.Interrupts.Enable (IRQ (P));
      Result := Keel.Ok;
   end Open;

   --------------
   -- Transfer --
   --------------

   function Line_High (Pin : Pin_Id) return Boolean is
     (RP2350_SVD.SIO_Pins.Input (RP2350_SVD.SIO_Pins.Pin (Pin)));

   --  One transfer: To, the bytes in Out_Data (0 .. Out_N - 1), then
   --  In_N bytes read
   procedure Transfer
     (P : Port_Id; To : Device_Address; Stat : out Status)
   is
      R        : I2C0_Peripheral renames Regs (P).all;
      Bytes    : constant Natural := 1 + State (P).Out_N + State (P).In_N
        + (if State (P).Out_N > 0 and then State (P).In_N > 0 then 1
           else 0);
      Budget   : constant Keel.Time.Time_Span :=
        Keel.Time.Microseconds
          (2 * Bytes * 9 * 1_000_000 / State (P).Rate
           + Stretch_Allowance_Us);
      Deadline : constant Keel.Time.Time := Keel.Time.Bare.Clock + Budget;
   begin
      State (P).Stats.Transfers := State (P).Stats.Transfers + 1;
      --  A bus that isn't idle can't START: a target holds a line
      if not Line_High (State (P).SDA)
        or else not Line_High (State (P).SCL)
      then
         Stat := Bus_Stuck;
         return;
      end if;
      --  IC_TAR changes only while the controller is off
      if State (P).Aimed /= Natural (To) then
         R.IC_ENABLE := (ENABLE => DISABLED, others => <>);
         loop
            exit when R.IC_ENABLE_STATUS.IC_EN = DISABLED;
         end loop;
         R.IC_TAR := (IC_TAR => IC_TAR_IC_TAR_Field (To), others => <>);
         R.IC_ENABLE := (ENABLE => ENABLED, others => <>);
         State (P).Aimed := Natural (To);
      end if;
      Clear_All (P);
      State (P).Next := 0;
      State (P).Got := 0;
      State (P).Result := Ok;
      State (P).Busy := True;
      Keel.Cortex_M.DMB;
      R.IC_INTR_MASK :=
        (Nothing with delta M_TX_EMPTY => DISABLED, M_RX_FULL => DISABLED,
                            M_TX_ABRT => DISABLED, M_STOP_DET => DISABLED);

      loop
         exit when not State (P).Busy;
         if Keel.Time.Bare.Clock > Deadline then
            --  Stop feeding, and take the controller off the bus
            R.IC_INTR_MASK := Nothing;
            R.IC_ENABLE := (ENABLE => DISABLED, others => <>);
            R.IC_ENABLE := (ENABLE => ENABLED, others => <>);
            State (P).Busy := False;
            State (P).Result := Timeout;
            State (P).Stats.Timeouts := State (P).Stats.Timeouts + 1;
         end if;
      end loop;
      Stat := State (P).Result;
   end Transfer;

   procedure Write
     (Bus  : in out Controller;
      To   : Device_Address;
      Data : Byte_Array;
      Stat : out Status)
   is
      P : constant Port_Id := Bus.Port;
   begin
      for I in Natural range 0 .. Data'Length - 1 loop
         State (P).Out_Data (I) := Data (Data'First + I);
      end loop;
      State (P).Out_N := Data'Length;
      State (P).In_N := 0;
      Transfer (P, To, Stat);
   end Write;

   procedure Read
     (Bus  : in out Controller;
      From : Device_Address;
      Data : out Byte_Array;
      Stat : out Status)
   is
      P : constant Port_Id := Bus.Port;
   begin
      State (P).Out_N := 0;
      State (P).In_N := Data'Length;
      Transfer (P, From, Stat);
      for I in Natural range 0 .. Data'Length - 1 loop
         Data (Data'First + I) := State (P).In_Data (I);
      end loop;
   end Read;

   procedure Write_Read
     (Bus     : in out Controller;
      To      : Device_Address;
      Command : Byte_Array;
      Data    : out Byte_Array;
      Stat    : out Status)
   is
      P : constant Port_Id := Bus.Port;
   begin
      for I in Natural range 0 .. Command'Length - 1 loop
         State (P).Out_Data (I) := Command (Command'First + I);
      end loop;
      State (P).Out_N := Command'Length;
      State (P).In_N := Data'Length;
      Transfer (P, To, Stat);
      for I in Natural range 0 .. Data'Length - 1 loop
         Data (Data'First + I) := State (P).In_Data (I);
      end loop;
   end Write_Read;

   -------------
   -- Recover --
   -------------

   --  The pins the bus clear drives, and half a period at the rate
   Clearing : Port_Id := I2C0;

   function Set_Of (Pin : Pin_Id) return RP2350_SVD.SIO_Pins.Pin_Set is
     ([for I in RP2350_SVD.SIO_Pins.Pin =>
         Natural (I) = Natural (Pin)]);

   --  Open drain from a push-pull pin: the output level stays low,
   --  and enabling the output pulls the line low (12.2.13)
   procedure Drive (Pin : Pin_Id; Low : Boolean) is
   begin
      if Low then
         RP2350_SVD.SIO_Pins.Enable_Output (Set_Of (Pin));
      else
         RP2350_SVD.SIO_Pins.Disable_Output (Set_Of (Pin));
      end if;
   end Drive;

   procedure Pull_SCL (Low : Boolean) is
   begin
      Drive (State (Clearing).SCL, Low);
   end Pull_SCL;

   procedure Pull_SDA (Low : Boolean) is
   begin
      Drive (State (Clearing).SDA, Low);
   end Pull_SDA;

   function SCL_High return Boolean is (Line_High (State (Clearing).SCL));
   function SDA_High return Boolean is (Line_High (State (Clearing).SDA));

   procedure Wait_Half is
      Half : constant Natural := 500_000 / State (Clearing).Rate + 1;
   begin
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Keel.Time.Microseconds (Half));
   end Wait_Half;

   procedure Clear_Lines is new Keel.Bus.I2C.Clear
     (Pull_SCL, Pull_SDA, SCL_High, SDA_High, Wait_Half);

   procedure Recover
     (Bus    : in out Controller;
      Result : out Clear_Result;
      Clocks : out Natural)
   is
      P : constant Port_Id := Bus.Port;
      R : I2C0_Peripheral renames Regs (P).all;
      Both : constant RP2350_SVD.SIO_Pins.Pin_Set :=
        [for I in RP2350_SVD.SIO_Pins.Pin =>
           Natural (I) = Natural (State (P).SDA)
           or else Natural (I) = Natural (State (P).SCL)];
   begin
      R.IC_INTR_MASK := Nothing;
      R.IC_ENABLE := (ENABLE => DISABLED, others => <>);
      Clearing := P;
      RP2350_SVD.SIO_Pins.Disable_Output (Both);
      RP2350_SVD.SIO_Pins.Output_Clear (Both);
      Select_Function (State (P).SDA, SIO_Function);
      Select_Function (State (P).SCL, SIO_Function);
      Clear_Lines (Result, Clocks);
      RP2350_SVD.SIO_Pins.Disable_Output (Both);
      Select_Function (State (P).SDA, I2C_Function);
      Select_Function (State (P).SCL, I2C_Function);
      Clear_All (P);
      R.IC_ENABLE := (ENABLE => ENABLED, others => <>);
      State (P).Stats.Recovers := State (P).Stats.Recovers + 1;
   end Recover;

   procedure Abandon
     (Bus  : in out Controller;
      From : Device_Address;
      Bits : Natural)
   is
      P : constant Port_Id := Bus.Port;
      R : I2C0_Peripheral renames Regs (P).all;
      Both : constant RP2350_SVD.SIO_Pins.Pin_Set :=
        [for I in RP2350_SVD.SIO_Pins.Pin =>
           Natural (I) = Natural (State (P).SDA)
           or else Natural (I) = Natural (State (P).SCL)];
      Frame : constant Natural := Natural (From) * 2 + 1;

      procedure Clock_Bit (Low : Boolean) is
      begin
         Pull_SDA (Low);
         Wait_Half;
         Pull_SCL (False);
         Wait_Half;
         Pull_SCL (True);
      end Clock_Bit;
   begin
      R.IC_INTR_MASK := Nothing;
      R.IC_ENABLE := (ENABLE => DISABLED, others => <>);
      Clearing := P;
      RP2350_SVD.SIO_Pins.Disable_Output (Both);
      RP2350_SVD.SIO_Pins.Output_Clear (Both);
      Select_Function (State (P).SDA, SIO_Function);
      Select_Function (State (P).SCL, SIO_Function);
      --  START: SDA falls while SCL is high
      Wait_Half;
      Pull_SDA (True);
      Wait_Half;
      Pull_SCL (True);
      for I in reverse 0 .. 7 loop
         Clock_Bit ((Frame / 2**I) mod 2 = 0);
      end loop;
      --  The target's ACK, then its data bits: SDA let go
      for I in 0 .. Bits loop
         Clock_Bit (False);
      end loop;
      --  SCL stays low; SDA is the target's
      Pull_SDA (False);
      Select_Function (State (P).SDA, I2C_Function);
      Clear_All (P);
      R.IC_ENABLE := (ENABLE => ENABLED, others => <>);
      Select_Function (State (P).SCL, I2C_Function);
   end Abandon;

   ------------
   -- Target --
   ------------

   procedure Open_Target
     (P        : Port_Id;
      SDA, SCL : Pin_Id;
      Address  : Device_Address;
      Result   : out Keel.Status;
      Priority : Keel.Interrupts.Priority := 4)
   is
      R : I2C0_Peripheral renames Regs (P).all;
   begin
      Take_Pins (SDA, SCL, Result);
      if Result /= Keel.Ok then
         return;
      end if;
      Reset_Block (P);
      R.IC_ENABLE := (ENABLE => DISABLED, others => <>);
      --  A target only: MASTER_MODE off, IC_SLAVE_DISABLE off
      R.IC_CON :=
        (MASTER_MODE          => DISABLED,
         IC_SLAVE_DISABLE     => SLAVE_ENABLED,
         STOP_DET_IFADDRESSED => ENABLED,
         others               => <>);
      R.IC_SAR := (IC_SAR => IC_SAR_IC_SAR_Field (Address), others => <>);
      R.IC_RX_TL.RX_TL := 0;
      Clear_All (P);
      State (P) := (Mode => Target, SDA => SDA, SCL => SCL, others => <>);
      R.IC_INTR_MASK :=
        (Nothing with delta M_RX_FULL => DISABLED, M_RD_REQ => DISABLED,
                            M_TX_ABRT => DISABLED);
      R.IC_ENABLE := (ENABLE => ENABLED, others => <>);
      Keel.Interrupts.Set_Priority (IRQ (P), Priority);
      Keel.Interrupts.Enable (IRQ (P));
   end Open_Target;

   function Peek (P : Port_Id; Reg : Byte) return Byte is
     (State (P).Memory (Natural (Reg)));

   procedure Poke (P : Port_Id; Reg : Byte; Value : Byte) is
   begin
      State (P).Memory (Natural (Reg)) := Value;
   end Poke;

   function Target_Traffic (P : Port_Id) return Natural is
     (State (P).Traffic);
end Keel.Bus.I2C.RP2350;
