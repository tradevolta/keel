--  SPDX-License-Identifier: Apache-2.0
with Interfaces;          use Interfaces;
with System;
with Keel.Bus.CAN.Elements;
with Keel.Clock;
with Keel.Clock.STM32G4;
with Keel.GPIO.STM32G4;   use Keel.GPIO.STM32G4;
with STM32G4_SVD;         use STM32G4_SVD;
with STM32G4_SVD.FDCAN;   use STM32G4_SVD.FDCAN;
with STM32G4_SVD.RCC;     use STM32G4_SVD.RCC;

package body Keel.Bus.CAN.STM32G4 is
   pragma Warnings (Off, "formal parameter ""Bus"" is not referenced");
   use type Keel.Time.Time;
   use type Keel.Clock.Frequency;

   --  GPIO_AF9_FDCAN1 (STM32CubeG4, stm32g4xx_hal_gpio_ex.h)
   CAN_AF : constant Alternate_Function := 9;
   RX_Pin : constant := 11;
   TX_Pin : constant := 12;

   R : FDCAN_Peripheral renames FDCAN1_Periph;

   --  FDCAN1's message RAM: the first 212 words of SRAMCAN at
   --  4000A400h (RM0440 Rev 9, Table 3 and 44.3.6, Figure 670). Rx
   --  FIFO 0 starts at byte 0B0h and the Tx buffers at 278h; each
   --  element is 18 words.
   type RAM_Words is array (0 .. 211) of Unsigned_32
     with Volatile_Components;
   RAM : RAM_Words
     with Import, Address => System'To_Address (16#4000_A400#);
   FIFO0_Word    : constant := 16#0B0# / 4;
   Tx_Word       : constant := 16#278# / 4;
   Element_Words : constant := 18;

   --  TXBAR (offset 0CCh), as a word: the SVD gives its AR field,
   --  a bit for each of the three buffers, one value for all three
   TXBAR : Unsigned_32
     with Volatile, Import, Address => System'To_Address (16#4000_64CC#);

   Opened   : Boolean    := False;
   Held     : Boolean    := False;   --  PA11 and PA12 reserved
   Timing   : Bit_Timing := (others => <>);
   Running  : Mode       := Normal;
   Last_LEC : Protocol_Error := None;
   Sent_N, Received_N, Lost_N, Restarts_N : Natural := 0;

   function Is_Open (Bus : Controller) return Boolean is (Opened);
   function Timing_Of (Bus : Controller) return Bit_Timing is (Timing);
   function Mode_Of (Bus : Controller) return Mode is (Running);
   function Last_Error (Bus : Controller) return Protocol_Error is
     (Last_LEC);
   function Sent (Bus : Controller) return Natural is (Sent_N);
   function Received (Bus : Controller) return Natural is (Received_N);
   function Lost (Bus : Controller) return Natural is (Lost_N);
   function Restarts (Bus : Controller) return Natural is (Restarts_N);

   procedure Bump (N : in out Natural) is
   begin
      if N < Natural'Last then
         N := N + 1;
      end if;
   end Bump;

   --  PSR, keeping its last error code: a read sets LEC to 7
   function Status_Register return FDCAN_PSR_Register is
      P   : constant FDCAN_PSR_Register := R.FDCAN_PSR;
      LEC : constant Protocol_Error :=
        Protocol_Error'Val (FDCAN_PSR_LEC_Field'Pos (P.LEC));
   begin
      if LEC /= No_Change then
         Last_LEC := LEC;
      end if;
      return P;
   end Status_Register;

   --  Wait up to Ms milliseconds for Ready
   generic
      with function Ready return Boolean;
   function Within (Ms : Positive) return Boolean;

   function Within (Ms : Positive) return Boolean is
      Deadline : constant Keel.Time.Time :=
        Keel.Time.Bare.Clock + Keel.Time.Milliseconds (Ms);
   begin
      loop
         if Ready then
            return True;
         elsif Keel.Time.Bare.Clock > Deadline then
            return False;
         end if;
      end loop;
   end Within;

   function HSE_Ready return Boolean is
     (RCC_Periph.RCC_CR.HSERDY = B_0x1);
   function In_Init return Boolean is (R.FDCAN_CCCR.INIT = B_0x1);
   function Out_Of_Init return Boolean is (R.FDCAN_CCCR.INIT = B_0x0);

   function HSE_Started is new Within (HSE_Ready);
   function Init_Set is new Within (In_Init);
   function Init_Cleared is new Within (Out_Of_Init);

   --  INIT takes effect within a few bits; Open sets it again and
   --  waits for it, so Close need not
   procedure Close (Bus : in out Controller) is
      pragma Unreferenced (Bus);
   begin
      R.FDCAN_CCCR.INIT := B_0x1;
      Opened := False;
   end Close;

   ----------
   -- Open --
   ----------

   procedure Open
     (Bus         : in out Controller;
      Rate        : Bit_Rate;
      Run         : Mode;
      Result      : out Keel.Status;
      Show_On_Pin : Boolean := False)
   is
      Found : Boolean;
   begin
      --  The time quantum clock must not be faster than PCLK1, which
      --  Keel runs at SYSCLK (44.3.3)
      if Keel.Clock.STM32G4.Sys_Frequency < HSE_Hz then
         Result := Keel.Not_Supported;
         return;
      end if;
      Solve (FDCAN_Limits, HSE_Hz, Rate, Recommended_Sample_Point,
             Timing, Found);
      if not Found then
         Result := Keel.Not_Supported;
         return;
      end if;

      --  The crystal (RCC_CR, 7.4.1), then FDCAN1's clock from it:
      --  FDCANSEL 00 is HSE (7.4.26), FDCANEN bit 25 (7.4.17)
      RCC_Periph.RCC_CR.HSEON := B_0x1;
      if not HSE_Started (100) then
         Result := Keel.Timeout;
         return;
      end if;
      RCC_Periph.RCC_CCIPR.FDCANSEL := 2#00#;
      RCC_Periph.RCC_APB1ENR1.FDCANEN := B_0x1;
      declare
         Back : constant RCC_APB1ENR1_Register := RCC_Periph.RCC_APB1ENR1
           with Unreferenced;
      begin
         null;
      end;

      --  The pins stay reserved after a Close, for the next Open
      if not Held then
         Reserve (Keel.GPIO.STM32G4.A, RX_Pin, CAN_AF, Result);
         if Result = Keel.Ok then
            Reserve (Keel.GPIO.STM32G4.A, TX_Pin, CAN_AF, Result);
         end if;
         if Result /= Keel.Ok then
            return;
         end if;
         Held := True;
      end if;

      --  Software initialization (44.3.4): INIT, read back, then CCE
      --  opens the configuration registers
      R.FDCAN_CCCR.INIT := B_0x1;
      if not Init_Set (10) then
         Result := Keel.Timeout;
         return;
      end if;
      R.FDCAN_CCCR.CCE := B_0x1;

      R.FDCAN_NBTP :=
        (NSJW   => FDCAN_NBTP_NSJW_Field (Timing.SJW - 1),
         NBRP   => FDCAN_NBTP_NBRP_Field (Timing.Prescaler - 1),
         NTSEG1 => FDCAN_NBTP_NTSEG1_Field (Timing.Phase1 - 1),
         NTSEG2 => FDCAN_NBTP_NTSEG2_Field (Timing.Phase2 - 1),
         others => <>);

      --  Bus monitoring is Listen_Only; LBCK with MON the internal
      --  loop-back, LBCK alone the external one (44.3.4)
      R.FDCAN_TEST.LBCK := B_0x0;
      R.FDCAN_CCCR.TEST := B_0x0;
      R.FDCAN_CCCR.MON := B_0x0;
      case Run is
         when Normal =>
            null;
         when Listen_Only =>
            R.FDCAN_CCCR.MON := B_0x1;
         when Loopback =>
            R.FDCAN_CCCR.TEST := B_0x1;
            R.FDCAN_TEST.LBCK := B_0x1;
            if not Show_On_Pin then
               R.FDCAN_CCCR.MON := B_0x1;
            end if;
      end case;

      --  No filter elements, frames that match none into FIFO 0,
      --  remote frames too, FIFO 0 blocking when full (44.4.19); the
      --  Tx buffers as a FIFO (44.4.26)
      R.FDCAN_RXGFC := (ANFS => B_0x0, ANFE => B_0x0, others => <>);
      R.FDCAN_TXBC := (TFQM => B_0x0, others => <>);
      for W of RAM loop
         W := 0;
      end loop;

      --  Out of initialization: CCE clears with INIT, and the FDCAN
      --  waits for 11 recessive bits before it joins the bus
      R.FDCAN_CCCR.INIT := B_0x0;
      if not Init_Cleared (10) then
         Result := Keel.Timeout;
         return;
      end if;
      Running := Run;
      Opened := True;
      Result := Keel.Ok;
   end Open;

   ----------
   -- Send --
   ----------

   procedure Send (Bus : in out Controller; F : Frame; Stat : out Status)
   is
      Q : constant FDCAN_TXFQS_Register := R.FDCAN_TXFQS;
   begin
      if Status_Register.BO = B_0x1 then
         Stat := Off_Bus;
      elsif Q.TFQF = B_0x1 then
         Stat := Full;
      else
         declare
            Put  : constant Natural := Natural (Q.TFQPI);
            Base : constant Natural := Tx_Word + Element_Words * Put;
            E    : constant Elements.Element := Elements.To_Tx (F);
         begin
            for I in E'Range loop
               RAM (Base + I) := E (I);
            end loop;
            TXBAR := Shift_Left (1, Put);
            Bump (Sent_N);
            Stat := Ok;
         end;
      end if;
   end Send;

   -------------
   -- Receive --
   -------------

   procedure Receive
     (Bus : in out Controller; F : out Frame; Got : out Boolean)
   is
      S : constant FDCAN_RXF0S_Register := R.FDCAN_RXF0S;
   begin
      if S.RF0L = B_0x1 then
         Bump (Lost_N);
         R.FDCAN_IR := (RF0L => B_0x1, others => <>);
      end if;
      Got := S.F0FL > 0;
      if not Got then
         F := (Id => Std (0), others => <>);
         return;
      end if;
      declare
         Get  : constant Natural := Natural (S.F0GI);
         Base : constant Natural := FIFO0_Word + Element_Words * Get;
         E    : Elements.Element;
      begin
         for I in E'Range loop
            E (I) := RAM (Base + I);
         end loop;
         F := Elements.From_Rx (E);
         --  Acknowledge it: the get index moves on (44.4.23)
         R.FDCAN_RXF0A := (F0AI => FDCAN_RXF0A_F0AI_Field (Get),
                           others => <>);
         Bump (Received_N);
      end;
   end Receive;

   -----------
   -- Check --
   -----------

   procedure Check (Bus : in out Controller; H : out Health) is
      E : constant FDCAN_ECR_Register := R.FDCAN_ECR;
      P : constant FDCAN_PSR_Register := Status_Register;
   begin
      H := (State   => (if P.BO = B_0x1 then Bus_Off
                        elsif P.EP = B_0x1 then Error_Passive
                        else Error_Active),
            TEC     => Natural (E.TEC),
            REC     => (if E.RP = B_0x1 then 128 else Natural (E.REC)),
            Warning => P.EW = B_0x1);
   end Check;

   -------------
   -- Restart --
   -------------

   procedure Restart (Bus : in out Controller) is
   begin
      if Status_Register.BO = B_0x1 and then R.FDCAN_CCCR.INIT = B_0x1
      then
         R.FDCAN_CCCR.INIT := B_0x0;
         Bump (Restarts_N);
      end if;
   end Restart;
end Keel.Bus.CAN.STM32G4;
