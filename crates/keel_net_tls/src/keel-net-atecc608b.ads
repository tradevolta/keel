--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.ATECC608B (experimental): ATECC608B secure element on any
--  Keel.Device I2C handle (design section 9.2). The private key stays
--  in the element; Sign asks the chip to ECDSA-sign a 32-byte digest
--  with a P-256 key in Slot. PSA crypto uses this through
--  Keel.Net.TLS.Use_Secure_Element.
with Keel.Device.I2C_Bus;

package Keel.Net.ATECC608B is

   Default_Address : constant := 16#60#;
   Default_Slot    : constant := 0;

   type ATECC608B_Handle
     (Bus : not null access Keel.Device.I2C_Bus.I2C_Handle'Class)
   is limited private;

   --  Wake the element and check the 4-byte wake token 04 11 33 43.
   procedure Open (D : in out ATECC608B_Handle; Stat : out Net_Status);

   procedure Close (D : in out ATECC608B_Handle; Stat : out Net_Status);

   function Is_Open (D : ATECC608B_Handle) return Boolean;

   --  ECDSA P-256 sign of Digest (32 bytes) with the key in Slot.
   --  Signature is R || S, 64 bytes.
   procedure Sign
     (D         : in out ATECC608B_Handle;
      Slot      : Natural;
      Digest    : Byte_Array;
      Signature : out Byte_Array;
      Stat      : out Net_Status)
     with Pre => Digest'Length = 32 and then Signature'Length = 64;

private
   type ATECC608B_Handle
     (Bus : not null access Keel.Device.I2C_Bus.I2C_Handle'Class)
   is limited record
      Opened : Boolean := False;
   end record;
end Keel.Net.ATECC608B;
