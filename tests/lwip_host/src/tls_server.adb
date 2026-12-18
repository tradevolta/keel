--  SPDX-License-Identifier: Apache-2.0
with System;
with Interfaces.C; use Interfaces.C;

package body TLS_Server is
   function C_Init (Cert_Path, Key_Path : char_array) return int
     with Import, Convention => C, External_Name => "srv_init";
   function C_Feed (Data : System.Address; Len : size_t) return int
     with Import, Convention => C, External_Name => "srv_feed";
   function C_Take (Data : System.Address; Max : size_t) return int
     with Import, Convention => C, External_Name => "srv_take";
   function C_Handshake return int
     with Import, Convention => C, External_Name => "srv_handshake";
   function C_Read (Data : System.Address; Max : size_t) return int
     with Import, Convention => C, External_Name => "srv_read";
   function C_Write (Data : System.Address; Len : size_t) return int
     with Import, Convention => C, External_Name => "srv_write";

   function Init (Cert_Path, Key_Path : String) return Integer is
     (Integer (C_Init (To_C (Cert_Path), To_C (Key_Path))));

   function Feed (Data : Byte_Array) return Integer is
   begin
      if Data'Length = 0 then
         return 0;
      end if;
      return Integer (C_Feed (Data'Address, size_t (Data'Length)));
   end Feed;

   procedure Take (Data : out Byte_Array; Len : out Natural) is
      N : int;
   begin
      Data := [others => 0];
      N := C_Take (Data'Address, size_t (Data'Length));
      Len := Natural (N);
   end Take;

   function Handshake return Integer is (Integer (C_Handshake));

   function Read (Data : out Byte_Array) return Integer is
   begin
      Data := [others => 0];
      return Integer (C_Read (Data'Address, size_t (Data'Length)));
   end Read;

   function Write (Data : Byte_Array) return Integer is
   begin
      if Data'Length = 0 then
         return 0;
      end if;
      return Integer (C_Write (Data'Address, size_t (Data'Length)));
   end Write;
end TLS_Server;
