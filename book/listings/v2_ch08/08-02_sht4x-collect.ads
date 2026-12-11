--  Read what Start measured. Not_Ready: Start wasn't called, or
--  the sensor is still measuring and refused the read. Bad_CRC:
--  either word failed its checksum; T and RH are then 0. Ok
--  ends the measurement: the device is no longer Measuring.
procedure Collect
  (Dev  : in out Device;
   Port : in out Bus.Controller;
   T    : out Centi_Celsius;
   RH   : out Centi_Percent;
   Stat : out Reading_Status;
   Addr : Device_Address := Default_Address)
  with Global => null,
       Post   =>
         (if Stat /= Ok then T = 0 and then RH = 0)
         and then (if Stat = Ok then not Measuring (Dev))
         and then (if not Measuring (Dev)'Old
                   then Stat = Not_Ready);
