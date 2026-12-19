--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.CYW43_Frames (experimental): proved checks for the
--  CYW43439 link boundary: SSID and key lengths, Ethernet frame
--  bounds, and a locally administered MAC. No RP2350 registers.
with Interfaces; use Interfaces;

package Keel.Net.CYW43_Frames
  with Pure, SPARK_Mode
is
   Max_SSID_Length : constant := 32;
   Max_Key_Length  : constant := 64;
   Min_Key_Length  : constant := 8;

   Min_Frame_Length : constant := 14;
   Max_Frame_Length : constant := 1518;

   type MAC_Address is array (1 .. 6) of Byte;
   No_MAC : constant MAC_Address := [others => 0];

   function Is_Valid_SSID (SSID : String) return Boolean is
     (SSID'Length in 1 .. Max_SSID_Length);

   --  Empty key: open network. Otherwise WPA2 PSK, 8 .. 64 bytes.
   function Is_Valid_Key (Key : String) return Boolean is
     (Key'Length = 0
      or else Key'Length in Min_Key_Length .. Max_Key_Length);

   function Is_Valid_Frame_Length (Length : Natural) return Boolean is
     (Length in Min_Frame_Length .. Max_Frame_Length);

   function Is_Valid_MAC (MAC : MAC_Address) return Boolean is
     (MAC /= No_MAC);

   --  IEEE 802: unicast, locally administered
   function Local_MAC_Of (B0, B1, B2, B3, B4, B5 : Byte)
     return MAC_Address
   is
     ([(B0 and 16#FE#) or 16#02#, B1, B2, B3, B4, B5]);
end Keel.Net.CYW43_Frames;
