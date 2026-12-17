--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.W5500_Frames (experimental): the W5500's SPI frame, buffer
--  split and ring pointers, in SPARK and proved. Numbers are from the
--  WIZnet W5500 Datasheet v1.1.0: the frame (section 2.2), the blocks
--  (section 2.2.2, Table 3), the common and socket registers (chapter
--  3 and 4).
with Interfaces; use Interfaces;

package Keel.Net.W5500_Frames
  with Pure, SPARK_Mode
is
   --  Offset address (16 bits) and control byte, then data
   Header_Size : constant := 3;

   subtype Socket_Number is Natural range 0 .. 7;

   type Block is (Common, Socket_Registers, Socket_Tx_Buffer,
                  Socket_Rx_Buffer);

   --  BSB[4:0] (common 0, socket n's registers 4n+1, TX buffer 4n+2,
   --  RX buffer 4n+3), RWB (1 writes), OM 00 (variable length data)
   function Control
     (Area : Block; Socket : Socket_Number; Write : Boolean) return Byte is
     (Byte ((if Area = Common then 0 else Socket * 4 + Block'Pos (Area))
            * 8 + (if Write then 4 else 0)));

   procedure Put_Header
     (Frame : in out Byte_Array; Address : Unsigned_16; Ctl : Byte)
     with Pre => Frame'Length >= Header_Size;

   --  Sn_RXBUF_SIZE and Sn_TXBUF_SIZE take 0, 1, 2, 4, 8 or 16 (KB);
   --  each direction's eight sizes share 16 KB
   subtype Buffer_KB is Natural range 0 .. 16
     with Static_Predicate => Buffer_KB in 0 | 1 | 2 | 4 | 8 | 16;
   type Split is array (Socket_Number) of Buffer_KB;

   function Total (S : Split) return Natural
     with Post => Total'Result <= 128;
   function Valid_Split (S : Split) return Boolean is (Total (S) <= 16);

   --  The reset value: 2 KB for every socket
   Default_Split : constant Split := [others => 2];

   function Bytes_Of (KB : Buffer_KB) return Natural is (KB * 1_024)
     with Post => Bytes_Of'Result <= 16_384;

   --  Sn_TX_WR and Sn_RX_RD are 16-bit offsets the chip maps into the
   --  socket's buffer itself (section 2.2.2), so moving one on is
   --  addition modulo 2**16, the carry dropped (Sn_TX_WR, Sn_RX_RD)
   function Advance (Pointer : Unsigned_16; Count : Natural)
     return Unsigned_16 is
     (Pointer + Unsigned_16 (Count mod 65_536));

   function U16_Of (High, Low : Byte) return Unsigned_16 is
     (Shift_Left (Unsigned_16 (High), 8) or Unsigned_16 (Low));

   --  The 8 bytes the W5500 puts before each UDP datagram it receives:
   --  sender address (4), sender port (2), data length (2), as in
   --  WIZnet's ioLibrary recvfrom
   UDP_Header_Size : constant := 8;
   procedure Parse_UDP_Header
     (H : Byte_Array; From : out IPv4_Address; Port : out Port_Number;
      Length : out Natural)
     with Pre  => H'Length = UDP_Header_Size,
          Post => Length <= 65_535;
end Keel.Net.W5500_Frames;
