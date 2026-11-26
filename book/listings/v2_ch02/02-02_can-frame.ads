--  A frame. A remote frame asks for the data frame with its
--  identifier: it has a length, but no data.
subtype Data_Length is Natural range 0 .. 8;
type Payload is array (0 .. 7) of Byte;

type Frame is record
   Id     : Identifier;
   Remote : Boolean     := False;
   Length : Data_Length := 0;
   Data   : Payload     := [others => 0];
end record;

--  Data past Length is 0, and a remote frame's is all 0: the form
--  a frame has when it comes off the bus
function Clean (F : Frame) return Boolean is
  (for all I in Payload'Range =>
     (if F.Remote or else I >= F.Length then F.Data (I) = 0));
