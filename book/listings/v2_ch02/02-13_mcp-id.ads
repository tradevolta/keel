--  The identifier in four registers, SIDH, SIDL, EID8 and EID0
--  (Registers 3-3 to 3-6): SIDH and the top of SIDL hold the
--  standard identifier, or an extended one's top 11 bits; bit 3
--  of SIDL, EXIDE, marks an extended one, whose low 18 bits are
--  in SIDL bits 1 and 0, EID8 and EID0
type Id_Bytes is array (0 .. 3) of Byte;
EXIDE : constant := 16#08#;

function Pack_Id (Id : Identifier) return Id_Bytes is
  (case Id.Kind is
      when Standard_Format =>
        [Byte (Id.Base / 8), Byte (Id.Base mod 8 * 32), 0, 0],
      when Extended_Format =>
        [Byte (Id.Full / 2**21),
         Byte (Id.Full / 2**18 mod 8 * 32 + EXIDE
               + Id.Full mod 2**18 / 2**16),
         Byte (Id.Full / 256 mod 256),
         Byte (Id.Full mod 256)]);

--  SIDH and the top three bits of SIDL
function Top_Bits (B : Id_Bytes) return Natural is
  (Natural (B (0)) * 8 + Natural (B (1)) / 32);

function Unpack_Id (B : Id_Bytes) return Identifier is
  (if Natural (B (1)) / EXIDE mod 2 = 0
   then Std (Standard_Id (Top_Bits (B)))
   else Ext (Extended_Id
               (Top_Bits (B) * 2**18 + Natural (B (1)) mod 4 * 2**16
                + Natural (B (2)) * 256 + Natural (B (3)))));

procedure Id_Round_Trip (Id : Identifier)
  with Ghost, Global => null,
       Post => Unpack_Id (Pack_Id (Id)) = Id;
