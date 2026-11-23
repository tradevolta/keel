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
