--  SPDX-License-Identifier: Apache-2.0
--  Keel.BLE.L2CAP (experimental): the LE fixed channels used by the
--  spike: ATT (CID 0x0004) and LE signalling (CID 0x0005). SPARK.
--  Core Specification Vol 3, Part A, section 2.1 (basic L2CAP header).
with Interfaces; use Interfaces;

package Keel.BLE.L2CAP
  with SPARK_Mode
is
   subtype Byte is Keel.BLE.Byte;
   subtype Byte_Array is Keel.BLE.Byte_Array;

   CID_ATT    : constant Unsigned_16 := 16#0004#;
   CID_LE_SIG : constant Unsigned_16 := 16#0005#;
   CID_SMP    : constant Unsigned_16 := 16#0006#;

   type Codec_Status is (Ok, Incomplete, Malformed, No_Room);

   procedure Build
     (Output  : in out Byte_Array;
      CID     : Unsigned_16;
      Payload : Byte_Array;
      Length  : out Natural;
      Stat    : out Codec_Status)
     with Pre  => Payload'Length <= 251,
          Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   procedure Parse
     (Input         : Byte_Array;
      CID           : out Unsigned_16;
      Payload_First : out Natural;
      Payload_Last  : out Natural;
      Payload_Len   : out Natural;
      Stat          : out Codec_Status)
     with Post => (if Stat = Ok
                   then Payload_Len + 4 = Input'Length
                        and then (if Payload_Len = 0
                                  then Payload_First = 0
                                       and then Payload_Last = 0
                                  else Payload_First >= Input'First
                                       and then Payload_Last <= Input'Last
                                       and then Payload_Last >= Payload_First
                                       and then
                                         Payload_Last - Payload_First + 1
                                           = Payload_Len)
                   else Payload_Len = 0);
end Keel.BLE.L2CAP;
