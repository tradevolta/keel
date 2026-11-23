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
