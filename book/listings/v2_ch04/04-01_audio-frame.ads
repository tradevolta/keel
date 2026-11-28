--  32 bits as they cross a FIFO: 32 PDM bits, the first at the
--  top, or one I2S frame
type Bits_32 is mod 2**32;
--  Words of bits or frames, as the drivers' rings hold them
type Bits_Array is array (Natural range <>) of Bits_32;

--  An I2S frame: left in the top half, right in the bottom, each
--  in two's complement. Shifted out from the top, that is the
--  order I2S sends them, most significant bit first.
function Left_Of (F : Bits_32) return Sample_16 is
  (if F / 2**16 >= 2**15 then Sample_16 (Integer (F / 2**16) - 2**16)
   else Sample_16 (F / 2**16));

function Right_Of (F : Bits_32) return Sample_16 is
  (if F mod 2**16 >= 2**15
   then Sample_16 (Integer (F mod 2**16) - 2**16)
   else Sample_16 (F mod 2**16));

function Pack (Left, Right : Sample_16) return Bits_32
  with Post => Left_Of (Pack'Result) = Left
               and then Right_Of (Pack'Result) = Right;

--  PDM bits for each sample, and I2S bit clocks in each frame
PDM_Ratio : constant := 64;
Frame_Bits : constant := 32;

--  A sample rate: the MAX98357A takes 8 kHz to 96 kHz
subtype Rate is Positive range 8_000 .. 96_000;

function Bit_Clock (Fs : Rate) return Positive is (Frame_Bits * Fs);
function PDM_Clock (Fs : Rate) return Positive is (PDM_Ratio * Fs);
