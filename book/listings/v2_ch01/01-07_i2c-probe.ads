--  Is anything at Dev? A one-byte read, which every device in this
--  book answers, as the Raspberry Pi SDK's bus scan does. Present
--  is False if nothing acknowledged; Stat says why the bus failed.
procedure Probe
  (Port    : in out Bus.Controller;
   Dev     : Device_Address;
   Present : out Boolean;
   Stat    : out Status)
  with Post => (if Present then Stat = Ok);

type Presence is array (Device_Address) of Boolean;

--  Probe every address from 0x08 to 0x77. Stops at the first
--  failure that isn't No_Device and says which.
procedure Scan
  (Port  : in out Bus.Controller;
   Found : out Presence;
   Count : out Natural;
   Stat  : out Status)
  with Post => Count <= Presence'Length;
