--  SPDX-License-Identifier: Apache-2.0
package body Keel.BLE.L2CAP
  with SPARK_Mode
is
   procedure Put_U16
     (Buf : in out Byte_Array; At_Pos : Buffer_Index; V : Unsigned_16)
     with Pre => At_Pos >= Buf'First
                 and then At_Pos < Buf'Last
                 and then At_Pos <= Buffer_Index'Last - 1
   is
   begin
      Buf (At_Pos)     := Byte (V and 16#FF#);
      Buf (At_Pos + 1) := Byte (Shift_Right (V, 8) and 16#FF#);
   end Put_U16;

   function Get_U16
     (Buf : Byte_Array; At_Pos : Buffer_Index) return Unsigned_16
   is
     (Unsigned_16 (Buf (At_Pos))
      or Shift_Left (Unsigned_16 (Buf (At_Pos + 1)), 8))
     with Pre => At_Pos >= Buf'First
                 and then At_Pos < Buf'Last
                 and then At_Pos <= Buffer_Index'Last - 1;

   procedure Build
     (Output  : in out Byte_Array;
      CID     : Unsigned_16;
      Payload : Byte_Array;
      Length  : out Natural;
      Stat    : out Codec_Status)
   is
      Need : constant Natural := 4 + Payload'Length;
   begin
      Length := 0;
      if Output'Length < Need then
         Stat := No_Room;
         return;
      end if;
      Put_U16 (Output, Output'First, Unsigned_16 (Payload'Length));
      Put_U16 (Output, Output'First + 2, CID);
      if Payload'Length > 0 then
         for I in Payload'Range loop
            pragma Loop_Invariant
              (Output'First + 4 + (I - Payload'First) <= Output'Last);
            Output (Output'First + 4 + (I - Payload'First)) := Payload (I);
         end loop;
      end if;
      Length := Need;
      Stat := Ok;
   end Build;

   procedure Parse
     (Input         : Byte_Array;
      CID           : out Unsigned_16;
      Payload_First : out Natural;
      Payload_Last  : out Natural;
      Payload_Len   : out Natural;
      Stat          : out Codec_Status)
   is
      Plen : Natural;
   begin
      CID := 0;
      Payload_First := 0;
      Payload_Last := 0;
      Payload_Len := 0;
      if Input'Length < 4 then
         Stat := Incomplete;
         return;
      end if;
      Plen := Natural (Get_U16 (Input, Input'First));
      CID := Get_U16 (Input, Input'First + 2);
      if Input'Length < 4 + Plen then
         Stat := Incomplete;
         CID := 0;
         return;
      end if;
      if Input'Length > 4 + Plen then
         Stat := Malformed;
         CID := 0;
         return;
      end if;
      Payload_Len := Plen;
      if Plen > 0 then
         Payload_First := Input'First + 4;
         Payload_Last := Input'First + 3 + Plen;
      end if;
      Stat := Ok;
   end Parse;
end Keel.BLE.L2CAP;
