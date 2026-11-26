--  SPDX-License-Identifier: Apache-2.0
--  Keel.USB.Endpoint_Registers: the USB_EPnR registers of ST's
--  full-speed device peripheral, as RM0440 Rev 9, 45.6.1 gives them
--  for the STM32G4 (the F0, F1, F3, L0 and L4 have the same). Their
--  bits work three ways: some keep what is written, CTR_RX and
--  CTR_TX are cleared by writing 0 and kept by writing 1, and the
--  STAT and DTOG bits toggle where a 1 is written. After models the
--  hardware; Write_For computes the word that gives the state asked
--  for, proved.
package Keel.USB.Endpoint_Registers
  with Pure, SPARK_Mode
is
   type Register is mod 2**16;

   --  STAT_RX and STAT_TX (Tables 427 and 430)
   type Handshake is (Disabled, Stall, NAK, Valid);

   CTR_RX  : constant Register := 2**15;
   DTOG_RX : constant Register := 2**14;
   STAT_RX : constant Register := 2#11# * 2**12;
   SETUP   : constant Register := 2**11;
   EP_TYPE : constant Register := 2#11# * 2**9;
   EP_KIND : constant Register := 2**8;
   CTR_TX  : constant Register := 2**7;
   DTOG_TX : constant Register := 2**6;
   STAT_TX : constant Register := 2#11# * 2**4;
   EA      : constant Register := 2#1111#;

   --  The bits that keep what is written, and those that toggle
   Read_Write : constant Register := EP_TYPE or EP_KIND or EA;
   Toggles    : constant Register := DTOG_RX or STAT_RX
                                     or DTOG_TX or STAT_TX;

   function RX_Of (R : Register) return Handshake is
     (Handshake'Val ((R / 2**12) mod 4));
   function TX_Of (R : Register) return Handshake is
     (Handshake'Val ((R / 2**4) mod 4));
   function Is_Set (R, Bit : Register) return Boolean is
     ((R and Bit) /= 0);

   --  EP_TYPE's codes: 00 bulk, 01 control, 10 isochronous, 11
   --  interrupt (Table 428)
   function Type_Bits (Kind : Transfer_Type) return Register is
     ((case Kind is
          when Bulk        => 0,
          when Control     => 1,
          when Isochronous => 2,
          when Interrupt   => 3) * 2**9);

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
end Keel.USB.Endpoint_Registers;
