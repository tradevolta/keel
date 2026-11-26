--  The setup packet, the eight bytes that start every control
--  transfer (9.3, Table 9-2): bmRequestType split into its three
--  fields, then bRequest, wValue, wIndex and wLength.
type Request_Kind is (Standard, Class, Vendor, Reserved);
type Recipient is (To_Device, To_Interface, To_Endpoint, To_Other);

type Setup_Packet is record
   To_Host : Boolean      := False;
   Kind    : Request_Kind := Standard;
   Target  : Recipient    := To_Device;
   Raw_To  : Byte         := 0;
   Request : Byte         := 0;
   Value   : Word         := 0;
   Index   : Word         := 0;
   Length  : Word         := 0;
end record;

subtype Setup_Bytes is Byte_Array (0 .. 7);

--  Fields are little-endian. Recipients 4 to 31 are reserved:
--  Target is To_Other and Raw_To keeps the number.
function High (W : Word) return Byte is (Byte (W / 256));
function Low (W : Word) return Byte is (Byte (W mod 256));
function To_Word (Lo, Hi : Byte) return Word is
  (Word (Hi) * 256 + Word (Lo))
  with Post => Low (To_Word'Result) = Lo
               and then High (To_Word'Result) = Hi;

function Type_Byte (S : Setup_Packet) return Byte is
  ((if S.To_Host then 16#80# else 0)
   + Byte (Request_Kind'Pos (S.Kind)) * 32
   + (if S.Target = To_Other and then S.Raw_To in 3 .. 31
      then S.Raw_To
      else Byte (Recipient'Pos (S.Target))));

function Encode (S : Setup_Packet) return Setup_Bytes is
  ([Type_Byte (S), S.Request, Low (S.Value), High (S.Value),
    Low (S.Index), High (S.Index), Low (S.Length),
    High (S.Length)]);

--  Decode and Encode are inverses: no bit of the eight is lost
function Decode (B : Setup_Bytes) return Setup_Packet
  with Post => Encode (Decode'Result) = B;
