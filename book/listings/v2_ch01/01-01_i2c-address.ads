--  A 7-bit address. 0x00 to 0x07 and 0x78 to 0x7F are reserved
--  (UM10204, 3.1.12, Table 4): a device never has one.
type Address is range 0 .. 16#7F#;
subtype Device_Address is Address range 16#08# .. 16#77#;

--  The first byte of a transfer: the address, then R/W, 1 to read
function Address_Byte (A : Address; Read : Boolean) return Byte is
  (Byte (A) * 2 + (if Read then 1 else 0));

--  What a transfer can come back with.
--  No_Device: nothing acknowledged the address.
--  Refused: the device acknowledged its address, then not a byte.
--  Lost_Arbitration: another controller took the bus.
--  Bus_Stuck: SDA or SCL was low when the bus should be idle.
--  Timeout: the transfer didn't end in time; a target stretched
--  SCL too long, or the controller hung.
type Status is
  (Ok, No_Device, Refused, Lost_Arbitration, Bus_Stuck, Timeout);
