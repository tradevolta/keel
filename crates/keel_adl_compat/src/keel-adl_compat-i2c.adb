--  SPDX-License-Identifier: Apache-2.0

package body Keel.ADL_Compat.I2C is
   use HAL;
   use HAL.I2C;
   use Keel.Bus.I2C;

   --  The 8-bit form to Keel's 7-bit address; False if it isn't one
   --  a device can have
   procedure To_Keel
     (Addr : I2C_Address; To : out Device_Address; Valid : out Boolean)
   is
      A : constant Natural := Natural (Addr / 2);
   begin
      Valid := A in Natural (Device_Address'First)
                    .. Natural (Device_Address'Last);
      To := (if Valid then Device_Address (A) else Device_Address'First);
   end To_Keel;

   function To_HAL (S : Keel.Bus.I2C.Status) return I2C_Status is
     (case S is
         when Ok      => HAL.I2C.Ok,
         when Timeout => Err_Timeout,
         when others  => Err_Error);

   function To_Bytes (D : I2C_Data) return Byte_Array is
     [for I in 0 .. D'Length - 1 =>
        Byte (D (D'First + I))];

   function Command
     (Mem_Addr : UInt16; Size : I2C_Memory_Address_Size)
      return Byte_Array
   is (case Size is
          when Memory_Size_8b  =>
             [0 => Byte (Mem_Addr and 16#FF#)],
          when Memory_Size_16b =>
             [Byte (Mem_Addr / 256),
              Byte (Mem_Addr and 16#FF#)]);

   procedure Copy_Back (From : Byte_Array; Data : out I2C_Data) is
   begin
      for I in 0 .. Data'Length - 1 loop
         Data (Data'First + I) := UInt8 (From (I));
      end loop;
   end Copy_Back;

   function Fits (N : Natural) return Boolean is
     (N in 1 .. Max_Transfer);

   overriding procedure Master_Transmit
     (This    : in out Port;
      Addr    : I2C_Address;
      Data    : I2C_Data;
      Status  : out I2C_Status;
      Timeout : Natural := 1000)
   is
      pragma Unreferenced (Timeout);
      To    : Device_Address;
      Valid : Boolean;
      S     : Keel.Bus.I2C.Status;
   begin
      To_Keel (Addr, To, Valid);
      if not Valid or else not Fits (Data'Length) then
         Status := Err_Error;
         return;
      end if;
      Bus.Write (This.Ctrl.all, To, To_Bytes (Data), S);
      Status := To_HAL (S);
   end Master_Transmit;

   overriding procedure Master_Receive
     (This    : in out Port;
      Addr    : I2C_Address;
      Data    : out I2C_Data;
      Status  : out I2C_Status;
      Timeout : Natural := 1000)
   is
      pragma Unreferenced (Timeout);
      To    : Device_Address;
      Valid : Boolean;
      S     : Keel.Bus.I2C.Status;
      B     : Byte_Array (0 .. Data'Length - 1);
   begin
      Data := [others => 0];
      To_Keel (Addr, To, Valid);
      if not Valid or else not Fits (Data'Length) then
         Status := Err_Error;
         return;
      end if;
      Bus.Read (This.Ctrl.all, To, B, S);
      Copy_Back (B, Data);
      Status := To_HAL (S);
   end Master_Receive;

   overriding procedure Mem_Write
     (This          : in out Port;
      Addr          : I2C_Address;
      Mem_Addr      : UInt16;
      Mem_Addr_Size : I2C_Memory_Address_Size;
      Data          : I2C_Data;
      Status        : out I2C_Status;
      Timeout       : Natural := 1000)
   is
      pragma Unreferenced (Timeout);
      To    : Device_Address;
      Valid : Boolean;
      S     : Keel.Bus.I2C.Status;
      Cmd   : constant Byte_Array := Command (Mem_Addr, Mem_Addr_Size);
   begin
      To_Keel (Addr, To, Valid);
      if not Valid or else not Fits (Cmd'Length + Data'Length) then
         Status := Err_Error;
         return;
      end if;
      --  The register address and the data in one write
      Bus.Write (This.Ctrl.all, To, Cmd & To_Bytes (Data), S);
      Status := To_HAL (S);
   end Mem_Write;

   overriding procedure Mem_Read
     (This          : in out Port;
      Addr          : I2C_Address;
      Mem_Addr      : UInt16;
      Mem_Addr_Size : I2C_Memory_Address_Size;
      Data          : out I2C_Data;
      Status        : out I2C_Status;
      Timeout       : Natural := 1000)
   is
      pragma Unreferenced (Timeout);
      To    : Device_Address;
      Valid : Boolean;
      S     : Keel.Bus.I2C.Status;
      B     : Byte_Array (0 .. Data'Length - 1);
   begin
      Data := [others => 0];
      To_Keel (Addr, To, Valid);
      if not Valid or else not Fits (Data'Length) then
         Status := Err_Error;
         return;
      end if;
      --  The register address, a repeated START, then the read
      Bus.Write_Read
        (This.Ctrl.all, To, Command (Mem_Addr, Mem_Addr_Size), B, S);
      Copy_Back (B, Data);
      Status := To_HAL (S);
   end Mem_Read;
end Keel.ADL_Compat.I2C;
