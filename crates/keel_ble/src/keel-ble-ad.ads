--  SPDX-License-Identifier: Apache-2.0
--  Keel.BLE.AD (experimental): Bluetooth advertising data (AD)
--  structures, Core Specification Supplement. Each structure is
--  Length, Type, Data. The encoder writes a 31-octet advertising
--  or scan-response payload. SPARK, proved free of run-time errors.
with Interfaces; use Interfaces;

package Keel.BLE.AD
  with SPARK_Mode
is
   subtype Byte is Keel.BLE.Byte;
   subtype Byte_Array is Keel.BLE.Byte_Array;
   subtype UUID_128 is Keel.BLE.UUID_128;

   Max_AD : constant := 31;

   --  Common AD types (CSS Part A, section 1)
   AD_Flags              : constant Byte := 16#01#;
   AD_Incomplete_UUID16  : constant Byte := 16#02#;
   AD_Complete_UUID16    : constant Byte := 16#03#;
   AD_Incomplete_UUID128 : constant Byte := 16#06#;
   AD_Complete_UUID128   : constant Byte := 16#07#;
   AD_Short_Name         : constant Byte := 16#08#;
   AD_Complete_Name      : constant Byte := 16#09#;
   AD_TX_Power           : constant Byte := 16#0A#;
   AD_Manufacturer       : constant Byte := 16#FF#;

   --  Flags bits (CSS Part A, 1.3)
   Flag_LE_Limited     : constant Byte := 16#01#;
   Flag_LE_General     : constant Byte := 16#02#;
   Flag_BR_EDR_Not_Supp : constant Byte := 16#04#;

   type Codec_Status is (Ok, Invalid, No_Room, Malformed);

   type Cursor is record
      Used : Natural := 0;  --  octets written into the 31-octet payload
   end record;

   procedure Reset (C : out Cursor)
     with Post => C.Used = 0;

   --  Append one AD structure. Data_Len is the Data field length;
   --  the Length octet is Data_Len + 1.
   procedure Append
     (Payload  : in out Byte_Array;
      C        : in out Cursor;
      AD_Type  : Byte;
      Data     : Byte_Array;
      Stat     : out Codec_Status)
     with Pre  => Payload'Length = Max_AD
                  and then C.Used <= Max_AD
                  and then Data'Length <= 29,
          Post => C.Used <= Max_AD
                  and then (if Stat /= Ok then C.Used = C.Used'Old);

   procedure Append_Flags
     (Payload : in out Byte_Array;
      C       : in out Cursor;
      Flags   : Byte;
      Stat    : out Codec_Status)
     with Pre  => Payload'Length = Max_AD and then C.Used <= Max_AD,
          Post => C.Used <= Max_AD
                  and then (if Stat /= Ok then C.Used = C.Used'Old);

   procedure Append_Name
     (Payload : in out Byte_Array;
      C       : in out Cursor;
      Name    : String;
      Stat    : out Codec_Status)
     with Pre  => Payload'Length = Max_AD and then C.Used <= Max_AD,
          Post => C.Used <= Max_AD
                  and then (if Stat /= Ok then C.Used = C.Used'Old);

   procedure Append_UUID16
     (Payload : in out Byte_Array;
      C       : in out Cursor;
      UUID    : Unsigned_16;
      Stat    : out Codec_Status)
     with Pre  => Payload'Length = Max_AD and then C.Used <= Max_AD,
          Post => C.Used <= Max_AD
                  and then (if Stat /= Ok then C.Used = C.Used'Old);

   procedure Append_UUID128
     (Payload : in out Byte_Array;
      C       : in out Cursor;
      UUID    : UUID_128;
      Stat    : out Codec_Status)
     with Pre  => Payload'Length = Max_AD and then C.Used <= Max_AD,
          Post => C.Used <= Max_AD
                  and then (if Stat /= Ok then C.Used = C.Used'Old);

   --  Walk AD structures. Next starts at Offset (0-based into
   --  Payload (Payload'First .. Payload'First + Used - 1)). On Ok,
   --  Type and Data bounds are inside the used prefix.
   procedure Next
     (Payload    : Byte_Array;
      Used       : Natural;
      Offset     : in out Natural;
      AD_Type    : out Byte;
      Data_First : out Natural;
      Data_Last  : out Natural;
      Data_Len   : out Natural;
      Stat       : out Codec_Status)
     with Pre  => Used <= Payload'Length and then Used <= Max_AD
                  and then Offset <= Used,
          Post => Offset <= Used
                  and then (if Stat /= Ok then Data_Len = 0);
end Keel.BLE.AD;
