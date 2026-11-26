--  FDCAN1's message RAM: the first 212 words of SRAMCAN at
--  4000A400h (RM0440 Rev 9, Table 3 and 44.3.6, Figure 670). Rx
--  FIFO 0 starts at byte 0B0h and the Tx buffers at 278h; each
--  element is 18 words.
type RAM_Words is array (0 .. 211) of Unsigned_32
  with Volatile_Components;
RAM : RAM_Words
  with Import, Address => System'To_Address (16#4000_A400#);
FIFO0_Word    : constant := 16#0B0# / 4;
Tx_Word       : constant := 16#278# / 4;
Element_Words : constant := 18;

--  TXBAR (offset 0CCh), as a word: the SVD gives its AR field,
--  a bit for each of the three buffers, one value for all three
TXBAR : Unsigned_32
  with Volatile, Import, Address => System'To_Address (16#4000_64CC#);
