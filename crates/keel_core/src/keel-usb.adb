--  SPDX-License-Identifier: Apache-2.0
package body Keel.USB
  with SPARK_Mode
is
   function Decode (B : Setup_Bytes) return Setup_Packet is
      T  : constant Byte := B (0);
      To : constant Byte := T and 16#1F#;
   begin
      pragma Assert
        (T = (if T >= 16#80# then 16#80# else 0)
             + ((T / 32) and 3) * 32 + To);
      return
        (To_Host => T >= 16#80#,
         Kind    => Request_Kind'Val ((T / 32) and 3),
         Target  => (if To <= 2 then Recipient'Val (To) else To_Other),
         Raw_To  => To,
         Request => B (1),
         Value   => To_Word (B (2), B (3)),
         Index   => To_Word (B (4), B (5)),
         Length  => To_Word (B (6), B (7)));
   end Decode;
end Keel.USB;
