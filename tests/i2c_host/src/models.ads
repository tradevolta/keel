--  SPDX-License-Identifier: Apache-2.0
--  Models of two chips for Keel.Bus.I2C.Fake, written from their
--  datasheets: an SHT4x that refuses reads while it measures, and a
--  VEML7700 whose count is the light divided by the resolution of
--  its current setting (linear, unlike the real part above 1000 lx)
with Interfaces;
with Keel.Bus.I2C; use Keel.Bus.I2C;

package Models is
   --  SHT4x: the raw words the next measurement returns, how many
   --  reads it refuses first, and whether to spoil a CRC
   SHT_T_Raw     : Natural := 16#6666#;
   SHT_RH_Raw    : Natural := 16#8000#;
   SHT_Busy      : Natural := 2;
   SHT_Bad_CRC   : Boolean := False;
   SHT_Refusals  : Natural := 0;

   procedure SHT_Write
     (Addr : Device_Address; Data : Byte_Array; Ack : out Boolean);
   procedure SHT_Read
     (Addr : Device_Address; Data : out Byte_Array; Ack : out Boolean);

   --  VEML7700: the light on it, in milli-lux, and its ALS_CONF_0
   VEML_Light : Long_Long_Integer := 0;
   VEML_Conf  : Interfaces.Unsigned_16 := 16#0001#;

   procedure VEML_Write
     (Addr : Device_Address; Data : Byte_Array; Ack : out Boolean);
   procedure VEML_Read
     (Addr : Device_Address; Data : out Byte_Array; Ack : out Boolean);
end Models;
