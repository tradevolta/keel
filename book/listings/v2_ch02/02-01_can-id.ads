--  The two identifier formats (CAN 2.0, Part B, 3.2.1): 11 bits
--  in a standard frame, 29 in an extended one. Two types, so a
--  number meant as one can't be passed as the other.
type Standard_Id is range 0 .. 2**11 - 1;
type Extended_Id is range 0 .. 2**29 - 1;

type Format is (Standard_Format, Extended_Format);

type Identifier (Kind : Format := Standard_Format) is record
   case Kind is
      when Standard_Format => Base : Standard_Id := 0;
      when Extended_Format => Full : Extended_Id := 0;
   end case;
end record;

function Std (N : Standard_Id) return Identifier is
  ((Kind => Standard_Format, Base => N));
function Ext (N : Extended_Id) return Identifier is
  ((Kind => Extended_Format, Full => N));

--  The seven most significant identifier bits must not all be
--  recessive (Part A, 3.1.1; Part B, 3.2.1): 7F0h and up in a
--  standard frame, 1FC00000h and up in an extended one. Keel
--  sends only identifiers that pass, and receives any.
function Sendable (Id : Identifier) return Boolean is
  (case Id.Kind is
      when Standard_Format => Id.Base < 16#7F0#,
      when Extended_Format => Id.Full < 16#1FC0_0000#);
