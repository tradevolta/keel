--  SPDX-License-Identifier: Apache-2.0
package body Keel.USB.Endpoint_Registers
  with SPARK_Mode
is
   function Stat_Bits (H : Handshake; Shift : Register) return Register
   is (Register (Handshake'Pos (H)) * Shift);

   function Write_For (Old : Register; C : Change) return Register is
      Want : constant Register :=
        Stat_Bits (C.RX, 2**12) or Stat_Bits (C.TX, 2**4);
   begin
      return C.Fixed
        or (if C.Clear_CTR_RX then 0 else CTR_RX)
        or (if C.Clear_CTR_TX then 0 else CTR_TX)
        or ((Old xor Want) and (STAT_RX or STAT_TX))
        or (if C.Reset_RX then Old and DTOG_RX else 0)
        or (if C.Reset_TX then Old and DTOG_TX else 0);
   end Write_For;
end Keel.USB.Endpoint_Registers;
