--  SPDX-License-Identifier: Apache-2.0
with Interfaces; use Interfaces;
with System; use System;
with System.Storage_Elements; use System.Storage_Elements;
with STM32G4_SVD.Flash; use STM32G4_SVD.Flash;

package body Keel.Flash.STM32G4 is
   Flash_Base : constant := 16#0800_0000#;

   Image_Limit : constant Character
     with Import, External_Name => "__keel_flash_end";

   function Image_End return Natural is
     (Natural (To_Integer (Image_Limit'Address) - Flash_Base));

   function Dual_Bank return Boolean is
     (FLASH_Periph.FLASH_OPTR.DBANK = B_0x1);

   --  FLASH_CR (3.7.6), written here as it is: the generated PNB
   --  field knows only pages 0 and 1
   type Page_Number is range 0 .. 127 with Size => 7;
   type CR_Register is record
      PG : Boolean := False;
      PER : Boolean := False;
      PNB : Page_Number := 0;
      BKER : Boolean := False;
      STRT : Boolean := False;
      LOCK : Boolean := False;
   end record
     with Volatile_Full_Access, Size => 32;
   for CR_Register use record
      PG   at 0 range 0 .. 0;
      PER  at 0 range 1 .. 1;
      PNB  at 0 range 3 .. 9;
      BKER at 0 range 11 .. 11;
      STRT at 0 range 16 .. 16;
      LOCK at 0 range 31 .. 31;
   end record;
   CR : CR_Register
     with Import, Address => FLASH_Periph.FLASH_CR'Address;

   --  The keys that unlock FLASH_CR (3.3.5)
   Key_1 : constant := 16#4567_0123#;
   Key_2 : constant := 16#CDEF_89AB#;

   function Errors return Boolean is
     (declare S : constant FLASH_SR_Register := FLASH_Periph.FLASH_SR;
      begin S.OPERR or else S.PROGERR or else S.WRPERR
            or else S.PGAERR or else S.SIZERR or else S.PGSERR
            or else S.MISSERR or else S.FASTERR);

   procedure Wait_Idle is
   begin
      loop
         exit when not FLASH_Periph.FLASH_SR.BSY;
      end loop;
   end Wait_Idle;

   --  Not busy, every error flag cleared (they clear on a write of
   --  1), FLASH_CR unlocked
   procedure Begin_Operation is
   begin
      Wait_Idle;
      FLASH_Periph.FLASH_SR :=
        (EOP => True, OPERR => True, PROGERR => True, WRPERR => True,
         PGAERR => True, SIZERR => True, PGSERR => True,
         MISSERR => True, FASTERR => True, RDERR => True,
         OPTVERR => True, others => <>);
      if CR.LOCK then
         FLASH_Periph.FLASH_KEYR := Key_1;
         FLASH_Periph.FLASH_KEYR := Key_2;
      end if;
   end Begin_Operation;

   --  Lock FLASH_CR again; then the data cache, which may hold what
   --  the page held before, is flushed, with it off (3.3.7)
   procedure End_Operation is
   begin
      CR := (LOCK => True, others => <>);
      FLASH_Periph.FLASH_ACR.DCEN := B_0x0;
      FLASH_Periph.FLASH_ACR.DCRST := B_0x1;
      FLASH_Periph.FLASH_ACR.DCRST := B_0x0;
      FLASH_Periph.FLASH_ACR.DCEN := B_0x1;
   end End_Operation;

   package body Region is
      Base : constant Natural :=
        (Bank_2 - Flash_Base) + First * Page_Size;

      function Usable return Boolean is
        (Dual_Bank and then First + Count <= Bank_Pages
         and then Base >= Image_End);

      procedure Read (Offset : Natural; Data : out Byte_Array) is
         subtype Bytes is Byte_Array (0 .. Count * Page_Size - 1);
         Mem : constant Bytes
           with Import, Address => To_Address (Bank_2)
                                   + Storage_Offset (First * Page_Size);
      begin
         for I in Data'Range loop
            Data (I) := Mem (Offset + I - Data'First);
         end loop;
      end Read;

      --  Standard programming, a double word at a time (3.3.7)
      procedure Program
        (Offset : Natural; Data : Byte_Array; Stat : out Status)
      is
         function Word (I : Natural) return Unsigned_32 is
           (Unsigned_32 (Data (I))
            or Shift_Left (Unsigned_32 (Data (I + 1)), 8)
            or Shift_Left (Unsigned_32 (Data (I + 2)), 16)
            or Shift_Left (Unsigned_32 (Data (I + 3)), 24));
      begin
         if not Usable or else not Aligned (Offset)
           or else not Aligned (Data'Length)
           or else Offset + Data'Length > Count * Page_Size
         then
            Stat := Not_Supported;
            return;
         end if;
         Begin_Operation;
         CR := (PG => True, others => <>);
         Stat := Ok;
         for U in 0 .. Data'Length / Program_Unit - 1 loop
            declare
               Into : constant Integer_Address :=
                 Integer_Address (Flash_Base + Base + Offset
                                  + U * Program_Unit);
               Low : Unsigned_32
                 with Import, Volatile, Address => To_Address (Into);
               High : Unsigned_32
                 with Import, Volatile,
                      Address => To_Address (Into + 4);
               I : constant Natural := Data'First + U * Program_Unit;
            begin
               Low := Word (I);
               High := Word (I + 4);
               Wait_Idle;
               --  EOP is set only with its interrupt enabled, so the
               --  error flags are what say it worked
               if Errors then
                  Stat := Not_Supported;
                  exit;
               end if;
            end;
         end loop;
         End_Operation;
      end Program;

      --  Page erase in bank 2 (3.3.6)
      procedure Erase (S : Natural; Stat : out Status) is
      begin
         if not Usable or else S >= Count then
            Stat := Not_Supported;
            return;
         end if;
         Begin_Operation;
         CR := (PER => True, PNB => Page_Number (First + S),
                BKER => True, others => <>);
         CR := (PER => True, PNB => Page_Number (First + S),
                BKER => True, STRT => True, others => <>);
         Wait_Idle;
         Stat := (if Errors then Not_Supported else Ok);
         End_Operation;
      end Erase;
   end Region;
end Keel.Flash.STM32G4;
