--  SPDX-License-Identifier: Apache-2.0
with Ada.Unchecked_Conversion;
with Interfaces; use Interfaces;
with System; use System;
with System.Storage_Elements; use System.Storage_Elements;
with Keel.Cortex_M;

package body Keel.Flash.RP2350 is
   --  Every call through a ROM pointer is checked by hand; and
   --  inside Run a check would call into flash
   pragma Suppress (All_Checks);

   XIP_Base : constant := 16#1000_0000#;

   Image_Limit : constant Character
     with Import, External_Name => "__keel_flash_end";

   function Image_End return Natural is
     (Natural (To_Integer (Image_Limit'Address) - XIP_Base));

   ---------------------------------------------------------------
   --  The ROM's functions (5.4.1, 5.4.8)
   ---------------------------------------------------------------

   type Void_Fn is access procedure
     with Convention => C;
   type Erase_Fn is access procedure
     (Addr : Unsigned_32; Count : Unsigned_32; Block_Size : Unsigned_32;
      Block_Cmd : Unsigned_8)
     with Convention => C;
   type Program_Fn is access procedure
     (Addr : Unsigned_32; Data : Address; Count : Unsigned_32)
     with Convention => C;
   type Lookup_Fn is access function
     (Code : Unsigned_32; Mask : Unsigned_32) return Address
     with Convention => C;

   function To_Void is new Ada.Unchecked_Conversion (Address, Void_Fn);
   function To_Erase is
     new Ada.Unchecked_Conversion (Address, Erase_Fn);
   function To_Program is
     new Ada.Unchecked_Conversion (Address, Program_Fn);
   function To_Lookup is
     new Ada.Unchecked_Conversion (Address, Lookup_Fn);

   --  rom_table_lookup's address, a halfword at 0x16 (5.4.1)
   Lookup_Pointer : constant Unsigned_16
     with Import, Volatile, Address => To_Address (16#16#);

   --  The Arm Secure entry of the function named by two letters
   RT_Flag_Func_Arm_Sec : constant := 16#0004#;

   function Lookup (C1, C2 : Character) return Address is
      Find : constant Lookup_Fn :=
        To_Lookup (To_Address (Integer_Address (Lookup_Pointer)));
   begin
      return Find (Character'Pos (C1) + 256 * Character'Pos (C2),
                   RT_Flag_Func_Arm_Sec);
   end Lookup;

   type ROM_Set is record
      Connect : Void_Fn;  --  'I','F': connect_internal_flash
      Exit_XIP : Void_Fn;  --  'E','X': flash_exit_xip
      Erase : Erase_Fn;  --  'R','E': flash_range_erase
      Program : Program_Fn;  --  'R','P': flash_range_program
      Flush : Void_Fn;  --  'F','C': flash_flush_cache
      Stub : Void_Fn;  --  the XIP setup function, copied
   end record;

   --  The boot ROM leaves a function that sets XIP up again in the
   --  first 256 bytes of boot RAM, which can't execute (5.2.7, flash
   --  boot): it runs from this copy, in SRAM
   type Words is array (0 .. 63) of Unsigned_32;
   Boot_RAM : Words
     with Import, Volatile, Address => To_Address (16#400E_0000#);
   Stub_Copy : Words with Alignment => 4;

   Fns : ROM_Set;
   Looked : Boolean := False;
   Found : Boolean := False;

   procedure Find_ROM is
   begin
      if Looked then
         return;
      end if;
      Looked := True;
      declare
         A : constant Address := Lookup ('I', 'F');
         B : constant Address := Lookup ('E', 'X');
         C : constant Address := Lookup ('R', 'E');
         D : constant Address := Lookup ('R', 'P');
         E : constant Address := Lookup ('F', 'C');
      begin
         Found := A /= Null_Address and then B /= Null_Address
           and then C /= Null_Address and then D /= Null_Address
           and then E /= Null_Address;
         if not Found then
            return;
         end if;
         for I in Words'Range loop
            Stub_Copy (I) := Boot_RAM (I);
         end loop;
         --  + 1: the Thumb bit, an odd address on purpose
         pragma Warnings (Off, "source alignment");
         Fns := (Connect => To_Void (A),
                 Exit_XIP => To_Void (B),
                 Erase => To_Erase (C),
                 Program => To_Program (D),
                 Flush => To_Void (E),
                 Stub => To_Void (Stub_Copy'Address + 1));
         pragma Warnings (On, "source alignment");
      end;
   end Find_ROM;

   ---------------------------------------------------------------
   --  The part that runs from RAM
   ---------------------------------------------------------------

   --  The QSPI pads (PADS_QSPI, SCLK to SS) and QMI window 1's
   --  timing and read format, which flash_exit_xip resets; saved and
   --  put back, as the SDK's hardware_flash does
   Pad_0 : Unsigned_32 with Import, Volatile,
     Address => To_Address (16#4004_0004#);
   Pad_1 : Unsigned_32 with Import, Volatile,
     Address => To_Address (16#4004_0008#);
   Pad_2 : Unsigned_32 with Import, Volatile,
     Address => To_Address (16#4004_000C#);
   Pad_3 : Unsigned_32 with Import, Volatile,
     Address => To_Address (16#4004_0010#);
   Pad_4 : Unsigned_32 with Import, Volatile,
     Address => To_Address (16#4004_0014#);
   Pad_5 : Unsigned_32 with Import, Volatile,
     Address => To_Address (16#4004_0018#);
   M1_Timing : Unsigned_32 with Import, Volatile,
     Address => To_Address (16#400D_0020#);
   M1_RFMT : Unsigned_32 with Import, Volatile,
     Address => To_Address (16#400D_0024#);
   M1_RCMD : Unsigned_32 with Import, Volatile,
     Address => To_Address (16#400D_0028#);

   --  Out of XIP, one ROM operation, back into XIP. Nothing here
   --  may touch flash: no calls but through F, no checks, no tables.
   procedure Run
     (F : ROM_Set;
      Erase : Boolean;
      Addr : Unsigned_32;
      Data : Address;
      Count : Unsigned_32)
     with Linker_Section => ".time_critical", No_Inline;

   procedure Run
     (F : ROM_Set;
      Erase : Boolean;
      Addr : Unsigned_32;
      Data : Address;
      Count : Unsigned_32)
   is
      P0 : constant Unsigned_32 := Pad_0;
      P1 : constant Unsigned_32 := Pad_1;
      P2 : constant Unsigned_32 := Pad_2;
      P3 : constant Unsigned_32 := Pad_3;
      P4 : constant Unsigned_32 := Pad_4;
      P5 : constant Unsigned_32 := Pad_5;
      T : constant Unsigned_32 := M1_Timing;
      RF : constant Unsigned_32 := M1_RFMT;
      RC : constant Unsigned_32 := M1_RCMD;
   begin
      F.Connect.all;
      F.Exit_XIP.all;
      if Erase then
         --  4 KB sector erases, or 64 KB D8h block erases where they
         --  fit (5.4.8.10)
         F.Erase (Addr, Count, 16#1_0000#, 16#D8#);
      else
         F.Program (Addr, Data, Count);
      end if;
      F.Flush.all;  --  also lets go of the chip select
      F.Stub.all;
      Pad_0 := P0;
      Pad_1 := P1;
      Pad_2 := P2;
      Pad_3 := P3;
      Pad_4 := P4;
      Pad_5 := P5;
      M1_Timing := T;
      M1_RFMT := RF;
      M1_RCMD := RC;
   end Run;

   procedure Masked
     (Erase : Boolean; Addr : Unsigned_32; Data : Address;
      Count : Unsigned_32)
   is
      Was_Off : constant Boolean := Keel.Cortex_M.Interrupts_Disabled;
   begin
      Keel.Cortex_M.Disable_Interrupts;
      Run (Fns, Erase, Addr, Data, Count);
      if not Was_Off then
         Keel.Cortex_M.Enable_Interrupts;
      end if;
   end Masked;

   ---------------------------------------------------------------
   --  Regions
   ---------------------------------------------------------------

   subtype Flash_Bytes is Byte_Array (0 .. Flash_Size - 1);
   XIP : constant Flash_Bytes
     with Import, Address => To_Address (XIP_Base);

   package body Region is
      Base : constant Natural := First * Sector_Size;

      function Usable return Boolean is
        (Base >= Image_End
         and then First + Count <= Flash_Size / Sector_Size);

      procedure Read (Offset : Natural; Data : out Byte_Array) is
      begin
         for I in Data'Range loop
            Data (I) := XIP (Base + Offset + I - Data'First);
         end loop;
      end Read;

      procedure Program
        (Offset : Natural; Data : Byte_Array; Stat : out Status)
      is
         Page : Byte_Array (0 .. Page_Size - 1);
         I : Natural := Data'First;
         At_B : Natural := Base + Offset;
      begin
         Find_ROM;
         if not Usable or else not Found
           or else not Aligned (Offset)
           or else not Aligned (Data'Length)
           or else Offset + Data'Length > Count * Sector_Size
         then
            Stat := Not_Supported;
            return;
         end if;
         --  Page by page: 0xFF where Data has nothing, which leaves
         --  those bytes as they are
         while I <= Data'Last loop
            declare
               Page_Start : constant Natural :=
                 At_B - At_B mod Page_Size;
               Within : constant Natural := At_B - Page_Start;
               Run_Length : constant Natural :=
                 Natural'Min (Page_Size - Within, Data'Last - I + 1);
            begin
               Page := [others => Erased];
               Page (Within .. Within + Run_Length - 1) :=
                 Data (I .. I + Run_Length - 1);
               Masked (False, Unsigned_32 (Page_Start), Page'Address,
                       Page_Size);
               I := I + Run_Length;
               At_B := At_B + Run_Length;
            end;
         end loop;
         Stat := Ok;
      end Program;

      procedure Erase (S : Natural; Stat : out Status) is
      begin
         Find_ROM;
         if not Usable or else not Found or else S >= Count then
            Stat := Not_Supported;
            return;
         end if;
         Masked (True, Unsigned_32 (Base + S * Sector_Size),
                 Null_Address, Sector_Size);
         Stat := Ok;
      end Erase;
   end Region;
end Keel.Flash.RP2350;
