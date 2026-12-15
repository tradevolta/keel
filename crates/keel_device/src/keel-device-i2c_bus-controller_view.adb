--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.I2C_Bus.Controller_View
  with SPARK_Mode => Off
is
   use type Keel.Bus.I2C.Device_Address;

   function Back
     (D : I2C_Handle'Class; S : Keel.Device.Status)
      return Keel.Bus.I2C.Status
   is (case S is
         when Ok => Keel.Bus.I2C.Ok,
         when Io_Error => D.Last_Bus_Status,
         when Not_Open => Keel.Bus.I2C.No_Device,
         when others => Keel.Bus.I2C.Refused);

   function Mine
     (D : I2C_Handle'Class; A : Keel.Bus.I2C.Device_Address)
      return Boolean
   is (D.Settings_Of.Device_Address = A);

   procedure Write
     (D : in out I2C_Handle'Class;
      To : Keel.Bus.I2C.Device_Address;
      Data : Byte_Array;
      Stat : out Keel.Bus.I2C.Status)
   is
      S : Keel.Device.Status;
   begin
      if not Mine (D, To) then
         Stat := Keel.Bus.I2C.Refused;
         return;
      end if;
      D.Write (Data, S);
      Stat := Back (D, S);
   end Write;

   procedure Read
     (D : in out I2C_Handle'Class;
      From : Keel.Bus.I2C.Device_Address;
      Data : out Byte_Array;
      Stat : out Keel.Bus.I2C.Status)
   is
      S : Keel.Device.Status;
   begin
      if not Mine (D, From) then
         Data := [others => 0];
         Stat := Keel.Bus.I2C.Refused;
         return;
      end if;
      D.Read (Data, S);
      Stat := Back (D, S);
   end Read;

   procedure Write_Read
     (D : in out I2C_Handle'Class;
      To : Keel.Bus.I2C.Device_Address;
      Command : Byte_Array;
      Data : out Byte_Array;
      Stat : out Keel.Bus.I2C.Status)
   is
      S : Keel.Device.Status;
   begin
      if not Mine (D, To) then
         Data := [others => 0];
         Stat := Keel.Bus.I2C.Refused;
         return;
      end if;
      D.Write_Read (Command, Data, S);
      Stat := Back (D, S);
   end Write_Read;
end Keel.Device.I2C_Bus.Controller_View;
