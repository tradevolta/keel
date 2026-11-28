--  With MCKOE off and 16-bit channels, CK = I2SxCLK / N and
--  Fs = CK / 32 (RM0440 42.7.4): N = 2 * I2SDIV + ODD, I2SDIV
--  from 2 to 255
procedure Set_Clock (R : in out SPI_Peripheral; N : Natural) is
begin
   R.I2SPR := (I2SDIV => I2SPR_I2SDIV_Field (N / 2), ODD => N mod 2 = 1,
               MCKOE => False, others => <>);
end Set_Clock;
