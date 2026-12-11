--  Send the measure command. The result is ready Measure_Time
--  later; until Collect reads it, the device is Measuring.
--  Dev is in out: it is a limited private object that lives
--  across calls. Start sets every field, so GNATprove notes
--  that it reads none.
pragma Warnings
  (GNATprove, Off, "unused initial value of ""Dev""");
procedure Start
  (Dev  : in out Device;
   Port : in out Bus.Controller;
   Stat : out Reading_Status;
   Addr : Device_Address := Default_Address)
  with Global => null,
       Post   => Measuring (Dev) = (Stat = Ok);
