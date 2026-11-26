--  What the register holds after Written is written over Old
function After (Old, Written : Register) return Register is
  ((Written and Read_Write)
   or (Old and Written and (CTR_RX or CTR_TX))
   or ((Old xor Written) and Toggles)
   or (Old and SETUP));

--  A change: each direction's handshake, which CTR flags to
--  clear, which data toggles to set back to DATA0, and the
--  endpoint's type, kind and address
type Change is record
   RX, TX       : Handshake;
   Clear_CTR_RX : Boolean := False;
   Clear_CTR_TX : Boolean := False;
   Reset_RX     : Boolean := False;
   Reset_TX     : Boolean := False;
   Fixed        : Register := 0;
end record
  with Dynamic_Predicate => (Change.Fixed and not Read_Write) = 0;

--  The word to write over Old. A CTR flag not cleared is written
--  1, so one the hardware sets between the read and the write
--  survives it.
function Write_For (Old : Register; C : Change) return Register
  with Post =>
    RX_Of (After (Old, Write_For'Result)) = C.RX
    and then TX_Of (After (Old, Write_For'Result)) = C.TX
    and then (After (Old, Write_For'Result) and Read_Write)
             = C.Fixed
    and then Is_Set (Write_For'Result, CTR_RX) = not C.Clear_CTR_RX
    and then Is_Set (Write_For'Result, CTR_TX) = not C.Clear_CTR_TX
    and then Is_Set (After (Old, Write_For'Result), CTR_RX)
             = (Is_Set (Old, CTR_RX) and not C.Clear_CTR_RX)
    and then Is_Set (After (Old, Write_For'Result), CTR_TX)
             = (Is_Set (Old, CTR_TX) and not C.Clear_CTR_TX)
    and then Is_Set (After (Old, Write_For'Result), DTOG_RX)
             = (Is_Set (Old, DTOG_RX) and not C.Reset_RX)
    and then Is_Set (After (Old, Write_For'Result), DTOG_TX)
             = (Is_Set (Old, DTOG_TX) and not C.Reset_TX);
