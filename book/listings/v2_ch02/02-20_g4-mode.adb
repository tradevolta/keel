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
