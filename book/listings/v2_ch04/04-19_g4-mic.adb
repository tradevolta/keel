--  Master receive, Philips, 16-bit data in 16-bit channels; the
--  receiver reads SD as CK rises (42.7.3), the bit a mic with
--  its select pin low drives while CK is low
Mic.I2SCFGR := (I2SMOD => True, I2SCFG => 2#11#, I2SSTD => 0,
                CKPOL => False, DATLEN => 0, CHLEN => False,
                others => <>);
Set_Clock (Mic, N);
Mic.CR2 := (RXDMAEN => True, others => <>);
