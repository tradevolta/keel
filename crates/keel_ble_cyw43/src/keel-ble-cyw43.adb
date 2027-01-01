--  SPDX-License-Identifier: Apache-2.0
with Interfaces.C;
with System;
with Keel.Time.Bare;
with RP2350_SVD.ROSC;
with Keel.BLE.Transport; use Keel.BLE.Transport;

package body Keel.BLE.CYW43 is
   use Interfaces.C;

   function C_Open return int
     with Import, Convention => C,
          External_Name => "keel_ble_cyw43_open";
   procedure C_Close
     with Import, Convention => C,
          External_Name => "keel_ble_cyw43_close";
   procedure C_Service
     with Import, Convention => C,
          External_Name => "keel_ble_cyw43_service";
   function C_Read (Buf : System.Address; Max_Len : size_t) return int
     with Import, Convention => C,
          External_Name => "keel_ble_cyw43_hci_read";
   function C_Write (Buf : System.Address; Len : size_t) return int
     with Import, Convention => C,
          External_Name => "keel_ble_cyw43_hci_write";

   function Ticks_Us return unsigned
     with Export, Convention => C,
          External_Name => "keel_cyw43_ticks_us";
   function Board_Id return unsigned
     with Export, Convention => C,
          External_Name => "keel_cyw43_board_id";

   function Ticks_Us return unsigned is
   begin
      if Keel.Time.Bare.Is_Started then
         return unsigned
           (Long_Long_Integer (Keel.Time.Bare.Clock) mod 2**32);
      end if;
      return 0;
   end Ticks_Us;

   function Board_Id return unsigned is
      Acc : unsigned := 16#4B45_454C#;
   begin
      for I in 1 .. 32 loop
         Acc := Acc * 2
           + (if RP2350_SVD.ROSC.ROSC_Periph.RANDOMBIT.RANDOMBIT
              then 1 else 0);
      end loop;
      return Acc;
   end Board_Id;

   overriding procedure Open
     (T : in out CYW43_Handle; Stat : out BLE_Status)
   is
      R : int;
   begin
      if Transport.Open_Flag (T) then
         Stat := In_Use;
         return;
      end if;
      R := C_Open;
      if R /= 0 then
         Stat := (if R = -4 then In_Use else Io_Error);
         return;
      end if;
      Transport.Mark_Open (T, True);
      Stat := Ok;
   end Open;

   overriding procedure Close
     (T : in out CYW43_Handle; Stat : out BLE_Status)
   is
   begin
      C_Close;
      Transport.Mark_Open (T, False);
      Stat := Ok;
   end Close;

   overriding procedure Send
     (T : in out CYW43_Handle; Packet : Byte_Array; Stat : out BLE_Status)
   is
      R : int;
      Buf : Byte_Array (0 .. Packet'Length - 1);
   begin
      if not Transport.Open_Flag (T) then
         Stat := Not_Open;
         return;
      end if;
      if Packet'Length < 2
        or else Packet'Length > Transport.Max_Packet
      then
         Stat := Invalid_Config;
         return;
      end if;
      for I in Packet'Range loop
         Buf (I - Packet'First) := Packet (I);
      end loop;
      R := C_Write (Buf'Address, size_t (Buf'Length));
      Stat := (if R = 0 then Ok else Io_Error);
   end Send;

   overriding procedure Receive
     (T : in out CYW43_Handle; Packet : out Byte_Array; Got : out Natural;
      Stat : out BLE_Status)
   is
      Buf : Byte_Array (0 .. Transport.Max_Packet - 1) := [others => 0];
      N : int;
   begin
      Got := 0;
      Packet := [others => 0];
      if not Transport.Open_Flag (T) then
         Stat := Not_Open;
         return;
      end if;
      N := C_Read (Buf'Address, size_t (Buf'Length));
      if N <= 0 then
         Stat := Ok;
         return;
      end if;
      if Natural (N) > Packet'Length then
         Stat := Protocol_Error;
         return;
      end if;
      Got := Natural (N);
      for I in 0 .. Got - 1 loop
         Packet (Packet'First + I) := Buf (I);
      end loop;
      Stat := Ok;
   end Receive;

   overriding procedure Service
     (T : in out CYW43_Handle; Stat : out BLE_Status)
   is
   begin
      if not Transport.Open_Flag (T) then
         Stat := Not_Open;
         return;
      end if;
      C_Service;
      Stat := Ok;
   end Service;
end Keel.BLE.CYW43;
