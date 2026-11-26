--  Arbitration. The arbitration field goes out most significant
--  bit first; 0 is dominant, and a node that sends a recessive
--  bit and reads back a dominant one stops sending. So the frame
--  whose field is the smaller number wins, and its bits arrive
--  undamaged. Key is that number: the base identifier, then RTR
--  (SRR in an extended frame), IDE, and in an extended frame the
--  18 low identifier bits and RTR.
type Key_Value is range 0 .. 2**32 - 1;

function Key (Id : Identifier; Remote : Boolean) return Key_Value is
  (case Id.Kind is
      when Standard_Format =>
        Key_Value (Id.Base) * 2**21 + (if Remote then 2**20 else 0),
      when Extended_Format =>
        Key_Value (Id.Full / 2**18) * 2**21 + 2**20 + 2**19
        + Key_Value (Id.Full mod 2**18) * 2
        + (if Remote then 1 else 0));

function Wins (A, B : Frame) return Boolean is
  (Key (A.Id, A.Remote) < Key (B.Id, B.Remote));

--  What follows from Key, proved. A standard frame beats an
--  extended one with the same base identifier; a data frame beats
--  a remote one with the same identifier; among standard frames
--  the lower identifier wins; and two frames tie only if their
--  identifiers and RTR bits are the same.
procedure Standard_First
  (S : Standard_Id; E : Extended_Id; R1, R2 : Boolean)
  with Ghost, Global => null,
       Pre  => Standard_Id (E / 2**18) = S,
       Post => Key (Std (S), R1) < Key (Ext (E), R2);

procedure Data_First (Id : Identifier)
  with Ghost, Global => null,
       Post => Key (Id, False) < Key (Id, True);

procedure Lower_First (A, B : Standard_Id; R1, R2 : Boolean)
  with Ghost, Global => null,
       Pre  => A < B,
       Post => Key (Std (A), R1) < Key (Std (B), R2);

procedure One_Winner (A, B : Identifier; R1, R2 : Boolean)
  with Ghost, Global => null,
       Pre  => Key (A, R1) = Key (B, R2),
       Post => A = B and then R1 = R2;
