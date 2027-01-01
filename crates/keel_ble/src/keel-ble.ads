--  SPDX-License-Identifier: Apache-2.0
--  Keel.BLE (experimental): Bluetooth Low Energy types for the
--  CYW43439 spike. Codecs live in child packages and are SPARK.
--  Status values follow Keel.Device.Status, then BLE-specific ones.
--  Keel.Status and Keel.Device.Status are unchanged.
with Interfaces;

package Keel.BLE
  with Pure, SPARK_Mode
is
   subtype Byte is Interfaces.Unsigned_8;
   subtype Buffer_Index is Natural range 0 .. 2**30 - 1;
   type Byte_Array is array (Buffer_Index range <>) of Byte;

   type BLE_Status is
     (Ok,
      In_Use,
      Not_Open,
      Not_Supported,
      Invalid_Config,
      Io_Error,
      Not_Ready,
      Would_Block,
      Timeout,
      Protocol_Error,
      No_Resources);

   --  Bluetooth device address, least significant octet first on HCI
   type BD_Addr is array (1 .. 6) of Byte;
   No_Addr : constant BD_Addr := [others => 0];

   --  128-bit UUID, least significant octet first (ATT order)
   type UUID_128 is array (1 .. 16) of Byte;
end Keel.BLE;
