--  SPDX-License-Identifier: Apache-2.0
with Keel.Bus.I2C.Clear;
with Keel.Clock;
with Keel.Clock.STM32G4;
with Keel.GPIO.STM32G4;  use Keel.GPIO.STM32G4;
with STM32G4_SVD;        use STM32G4_SVD;
with STM32G4_SVD.GPIO;   use STM32G4_SVD.GPIO;
with STM32G4_SVD.I2C;    use STM32G4_SVD.I2C;
with STM32G4_SVD.RCC;    use STM32G4_SVD.RCC;

package body Keel.Bus.I2C.STM32G4 is
   pragma Warnings (Off, "formal parameter ""Bus"" is not referenced");
   use type Keel.Time.Time;

   --  GPIO_AF4_I2C1 (STM32CubeG4, stm32g4xx_hal_gpio_ex.h)
   I2C_AF  : constant Alternate_Function := 4;
   SCL_Pin : constant := 8;
   SDA_Pin : constant := 9;

   R  : I2C_Peripheral renames I2C1_Periph;
   PB : GPIO_Peripheral renames GPIOB_Periph;

   Opened : Boolean := False;
   Speed  : Bus_Rate := 100_000;
   Timing : ST_Timing;

   function Is_Open (Bus : Controller) return Boolean is (Opened);
   function Timing_Of (Bus : Controller) return ST_Timing is (Timing);

   ----------
   -- Open --
   ----------

   procedure Open
     (Bus    : in out Controller;
      Rate   : Bus_Rate;
      Result : out Keel.Status)
   is
      PCLK1 : constant Keel.Clock.Frequency :=
        Keel.Clock.STM32G4.Sys_Frequency;
      Found : Boolean;
   begin
      if PCLK1 not in 1_000_000 .. 500_000_000 then
         Result := Keel.Not_Supported;
         return;
      end if;
      Solve_ST (Clock_Hz (PCLK1), Rate, Timing, Found);
      if not Found then
         Result := Keel.Not_Supported;
         return;
      end if;
      Reserve (Keel.GPIO.STM32G4.B, SCL_Pin, I2C_AF, Result);
      if Result = Keel.Ok then
         Reserve (Keel.GPIO.STM32G4.B, SDA_Pin, I2C_AF, Result);
      end if;
      if Result /= Keel.Ok then
         return;
      end if;
      --  The bus lines are open drain (GPIOx_OTYPER)
      PB.OTYPER.OT.Arr (SCL_Pin) := True;
      PB.OTYPER.OT.Arr (SDA_Pin) := True;

      RCC_Periph.RCC_APB1ENR1.I2C1EN := B_0x1;
      declare
         Back : constant RCC_APB1ENR1_Register := RCC_Periph.RCC_APB1ENR1
           with Unreferenced;
      begin
         null;
      end;
      RCC_Periph.RCC_APB1RSTR1.I2C1RST := B_0x1;
      RCC_Periph.RCC_APB1RSTR1.I2C1RST := B_0x0;

      --  TIMINGR only while PE is 0 (39.4.5); the analog filter on,
      --  the digital filter off, as Solve_ST assumes
      R.CR1.PE := False;
      R.TIMINGR :=
        (PRESC  => TIMINGR_PRESC_Field (Timing.PRESC),
         SCLDEL => TIMINGR_SCLDEL_Field (Timing.SCLDEL),
         SDADEL => TIMINGR_SDADEL_Field (Timing.SDADEL),
         SCLH   => TIMINGR_SCLH_Field (Timing.SCLH),
         SCLL   => TIMINGR_SCLL_Field (Timing.SCLL),
         others => <>);
      R.CR1 := (PE => True, others => <>);
      Speed := Rate;
      Opened := True;
      Result := Keel.Ok;
   end Open;

   --------------
   -- Transfer --
   --------------

   function Deadline (Bytes : Natural) return Keel.Time.Time is
     (Keel.Time.Bare.Clock
      + Keel.Time.Microseconds
          (2 * (Bytes + 1) * 9 * 1_000_000 / Speed
           + Stretch_Allowance_Us));

   --  After a failure: clear the flags; PE off and on resets the
   --  peripheral's state machine (39.4.6)
   procedure Reset_Peripheral is
   begin
      R.CR1.PE := False;
      loop
         exit when not R.CR1.PE;
      end loop;
      R.CR1.PE := True;
   end Reset_Peripheral;

   --  Wait until Ready says so, or a NACK, arbitration loss or bus
   --  error, or the deadline
   generic
      with function Ready return Boolean;
   procedure Wait (Until_T : Keel.Time.Time; Stat : out Status);

   procedure Wait (Until_T : Keel.Time.Time; Stat : out Status) is
   begin
      loop
         declare
            F : constant ISR_Register := R.ISR;
         begin
            if F.NACKF then
               --  The STOP follows a NACK with AUTOEND (39.4.9)
               R.ICR := (NACKCF => True, STOPCF => True, others => <>);
               Stat := Refused;
               return;
            elsif F.ARLO then
               R.ICR := (ARLOCF => True, others => <>);
               Stat := Lost_Arbitration;
               return;
            elsif F.BERR then
               R.ICR := (BERRCF => True, others => <>);
               Reset_Peripheral;
               Stat := Bus_Stuck;
               return;
            elsif Ready then
               Stat := Ok;
               return;
            elsif Keel.Time.Bare.Clock > Until_T then
               Reset_Peripheral;
               Stat := Timeout;
               return;
            end if;
         end;
      end loop;
   end Wait;

   function TX_Ready return Boolean is (R.ISR.TXIS);
   function RX_Ready return Boolean is (R.ISR.RXNE);
   function Stopped return Boolean is (R.ISR.STOPF);
   function Turned return Boolean is (R.ISR.TC);

   procedure Wait_TX is new Wait (TX_Ready);
   procedure Wait_RX is new Wait (RX_Ready);
   procedure Wait_Stop is new Wait (Stopped);
   procedure Wait_TC is new Wait (Turned);

   --  START: the address, the direction, the count, and whether the
   --  peripheral sends the STOP itself (CR2, 39.9.2)
   procedure Start (To : Device_Address; Read : Boolean; N : Natural;
                    Auto_End : Boolean) is
   begin
      R.CR2 :=
        (SADD    => CR2_SADD_Field (Natural (To) * 2),
         RD_WRN  => Read,
         NBYTES  => CR2_NBYTES_Field (N),
         AUTOEND => Auto_End,
         START   => True,
         others  => <>);
   end Start;

   procedure Send
     (To : Device_Address; Data : Byte_Array; Auto_End : Boolean;
      Until_T : Keel.Time.Time; Stat : out Status) is
   begin
      Start (To, False, Data'Length, Auto_End);
      for I in Data'Range loop
         Wait_TX (Until_T, Stat);
         if Stat = Refused and then I = Data'First then
            --  Not even the address was acknowledged
            Stat := No_Device;
         end if;
         if Stat /= Ok then
            return;
         end if;
         R.TXDR.TXDATA := TXDR_TXDATA_Field (Data (I));
      end loop;
      if Auto_End then
         Wait_Stop (Until_T, Stat);
         R.ICR := (STOPCF => True, others => <>);
      else
         Wait_TC (Until_T, Stat);
      end if;
   end Send;

   procedure Receive
     (From : Device_Address; Data : out Byte_Array;
      Until_T : Keel.Time.Time; Stat : out Status) is
   begin
      Data := [others => 0];
      Start (From, True, Data'Length, True);
      for X of Data loop
         Wait_RX (Until_T, Stat);
         if Stat = Refused then
            --  A read is NACKed only at the address
            Stat := No_Device;
         end if;
         if Stat /= Ok then
            return;
         end if;
         X := Byte (R.RXDR.RXDATA);
      end loop;
      Wait_Stop (Until_T, Stat);
      R.ICR := (STOPCF => True, others => <>);
   end Receive;

   --  Check the bus is idle before a START (39.4.9): BUSY is set
   --  from a START until a STOP, whoever sent them
   function Idle return Boolean is (not R.ISR.BUSY);

   procedure Write
     (Bus  : in out Controller;
      To   : Device_Address;
      Data : Byte_Array;
      Stat : out Status) is
   begin
      if not Idle then
         Stat := Bus_Stuck;
         return;
      end if;
      Send (To, Data, True, Deadline (Data'Length), Stat);
   end Write;

   procedure Read
     (Bus  : in out Controller;
      From : Device_Address;
      Data : out Byte_Array;
      Stat : out Status) is
   begin
      Data := [others => 0];
      if not Idle then
         Stat := Bus_Stuck;
         return;
      end if;
      Receive (From, Data, Deadline (Data'Length), Stat);
   end Read;

   procedure Write_Read
     (Bus     : in out Controller;
      To      : Device_Address;
      Command : Byte_Array;
      Data    : out Byte_Array;
      Stat    : out Status)
   is
      Until_T : constant Keel.Time.Time :=
        Deadline (Command'Length + Data'Length + 1);
   begin
      Data := [others => 0];
      if not Idle then
         Stat := Bus_Stuck;
         return;
      end if;
      --  No STOP after the command: TC, then a repeated START
      Send (To, Command, False, Until_T, Stat);
      if Stat = Ok then
         Receive (To, Data, Until_T, Stat);
      end if;
   end Write_Read;

   -------------
   -- Recover --
   -------------

   procedure Drive (Pin : Natural; Low : Boolean) is
   begin
      --  Open drain with the output register low: output mode pulls
      --  the line low, input mode lets it go
      PB.MODER.Arr (Pin) := (if Low then 2#01# else 2#00#);
   end Drive;

   procedure Pull_SCL (Low : Boolean) is
   begin
      Drive (SCL_Pin, Low);
   end Pull_SCL;

   procedure Pull_SDA (Low : Boolean) is
   begin
      Drive (SDA_Pin, Low);
   end Pull_SDA;

   function SCL_High return Boolean is (PB.IDR.IDR.Arr (SCL_Pin));
   function SDA_High return Boolean is (PB.IDR.IDR.Arr (SDA_Pin));

   procedure Wait_Half is
   begin
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock
         + Keel.Time.Microseconds (500_000 / Speed + 1));
   end Wait_Half;

   procedure Clear_Lines is new Keel.Bus.I2C.Clear
     (Pull_SCL, Pull_SDA, SCL_High, SDA_High, Wait_Half);

   procedure Recover
     (Bus    : in out Controller;
      Result : out Clear_Result;
      Clocks : out Natural) is
   begin
      R.CR1.PE := False;
      PB.BSRR := (BR => (As_Array => True,
                         Arr => [SCL_Pin | SDA_Pin => True,
                                 others => False]),
                  others => <>);
      Drive (SCL_Pin, False);
      Drive (SDA_Pin, False);
      Clear_Lines (Result, Clocks);
      --  Back to the peripheral: alternate function mode
      PB.MODER.Arr (SCL_Pin) := 2#10#;
      PB.MODER.Arr (SDA_Pin) := 2#10#;
      R.CR1.PE := True;
   end Recover;
end Keel.Bus.I2C.STM32G4;
