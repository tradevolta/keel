--  The line coding (PSTN 1.2, 6.3.11, Table 17): what the host's
--  terminal asked for. A USB serial port has no baud rate of its
--  own, so Keel keeps it and shows it, and changes nothing.
type Stop_Bits is (One, One_And_A_Half, Two);
type Parity_Kind is (None, Odd, Even, Mark, Space);
subtype Data_Bits is Byte
  with Static_Predicate => Data_Bits in 5 | 6 | 7 | 8 | 16;

type Line_Coding is record
   Rate   : Interfaces.Unsigned_32 := 115_200;
   Stop   : Stop_Bits              := One;
   Parity : Parity_Kind            := None;
   Bits   : Data_Bits              := 8;
end record;

subtype Coding_Bytes is Byte_Array (0 .. 6);

function Encode (L : Line_Coding) return Coding_Bytes;

--  Valid: B is a line coding; otherwise L is the default
procedure Decode
  (B : Coding_Bytes; L : out Line_Coding; Valid : out Boolean)
  with Post => (if Valid then Encode (L) = B);
