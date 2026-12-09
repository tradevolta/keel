--  SPDX-License-Identifier: Apache-2.0
package body Fake_I2C
  with SPARK_Mode => Off
is
   use type Keel.Bus.I2C.Byte;
   use type Keel.Bus.I2C.Address;

   function Take_Failure
     (C : in out Controller; Stat : out Keel.Bus.I2C.Status) return Boolean is
   begin
      if C.Failing then
         C.Failing := False;
         Stat := C.Failure;
         return True;
      end if;
      Stat := Keel.Bus.I2C.Ok;
      return False;
   end Take_Failure;

   procedure Fail_Next
     (C : in out Controller; Stat : Keel.Bus.I2C.Status) is
   begin
      C.Failing := True;
      C.Failure := Stat;
   end Fail_Next;

   procedure Set_Register
     (C : in out Controller;
      Reg : Keel.Bus.I2C.Byte;
      Value : Keel.Bus.I2C.Byte) is
   begin
      C.Regs (Reg) := Value;
   end Set_Register;

   function Register
     (C : Controller; Reg : Keel.Bus.I2C.Byte) return Keel.Bus.I2C.Byte is
     (C.Regs (Reg));

   procedure Write
     (Bus  : in out Controller;
      To   : Keel.Bus.I2C.Device_Address;
      Data : Keel.Bus.I2C.Byte_Array;
      Stat : out Keel.Bus.I2C.Status)
   is
      Reg : Keel.Bus.I2C.Byte;
   begin
      if Take_Failure (Bus, Stat) then
         return;
      elsif To /= Bus.Address then
         Stat := Keel.Bus.I2C.No_Device;
         return;
      elsif Data'Length = 0 then
         Stat := Keel.Bus.I2C.Refused;
         return;
      end if;
      Reg := Data (Data'First);
      for J in Data'First + 1 .. Data'Last loop
         Bus.Regs (Reg) := Data (J);
         Reg := Reg + 1;
      end loop;
      Bus.Pointer := Data (Data'First);
      Bus.Writes := Bus.Writes + 1;
      Stat := Keel.Bus.I2C.Ok;
   end Write;

   procedure Read
     (Bus  : in out Controller;
      From : Keel.Bus.I2C.Device_Address;
      Data : out Keel.Bus.I2C.Byte_Array;
      Stat : out Keel.Bus.I2C.Status)
   is
      Reg : Keel.Bus.I2C.Byte := Bus.Pointer;
   begin
      if Take_Failure (Bus, Stat) then
         return;
      elsif From /= Bus.Address then
         Stat := Keel.Bus.I2C.No_Device;
         return;
      elsif Data'Length = 0 then
         Stat := Keel.Bus.I2C.Refused;
         return;
      end if;
      for J in Data'Range loop
         Data (J) := Bus.Regs (Reg);
         Reg := Reg + 1;
      end loop;
      Stat := Keel.Bus.I2C.Ok;
   end Read;

   procedure Write_Read
     (Bus     : in out Controller;
      To      : Keel.Bus.I2C.Device_Address;
      Command : Keel.Bus.I2C.Byte_Array;
      Data    : out Keel.Bus.I2C.Byte_Array;
      Stat    : out Keel.Bus.I2C.Status)
   is
      Reg : Keel.Bus.I2C.Byte;
   begin
      if Take_Failure (Bus, Stat) then
         return;
      elsif To /= Bus.Address then
         Stat := Keel.Bus.I2C.No_Device;
         return;
      elsif Command'Length = 0 or else Data'Length = 0 then
         Stat := Keel.Bus.I2C.Refused;
         return;
      end if;
      Reg := Command (Command'First);
      for J in Data'Range loop
         Data (J) := Bus.Regs (Reg);
         Reg := Reg + 1;
      end loop;
      Stat := Keel.Bus.I2C.Ok;
   end Write_Read;
end Fake_I2C;
