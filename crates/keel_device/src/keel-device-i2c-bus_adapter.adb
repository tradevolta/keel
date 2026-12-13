--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.I2c.Bus_Adapter
  with SPARK_Mode => Off
is
   use type Keel.Bus.I2C.Status;

   function To_Status
     (S : Keel.Bus.I2C.Status) return Keel.Device.Status
   is (if S = Keel.Bus.I2C.Ok then Ok else Io_Error);

   procedure Create
     (D : in out Device;
      Settings : Connection_Settings;
      Stat : out Keel.Device.Status) is
   begin
      if D.Opened then
         Stat := In_Use;
         return;
      end if;
      D.Settings := Settings;
      D.Opened := True;
      D.Last_Bus := Keel.Bus.I2C.Ok;
      Stat := Ok;
   end Create;

   procedure Dispose (D : in out Device) is
   begin
      D.Opened := False;
   end Dispose;

   overriding procedure Write
     (D : in out Device;
      Data : Byte_Array;
      Stat : out Keel.Device.Status)
   is
      S : Keel.Bus.I2C.Status;
   begin
      if not D.Opened then
         Stat := Not_Open;
      elsif not Valid_Length (Data'Length) then
         Stat := Invalid_Config;
      else
         Bus.Write (D.Port.all, D.Settings.Device_Address, Data, S);
         D.Last_Bus := S;
         Stat := To_Status (S);
      end if;
   end Write;

   overriding procedure Read
     (D : in out Device;
      Data : out Byte_Array;
      Stat : out Keel.Device.Status)
   is
      S : Keel.Bus.I2C.Status;
   begin
      if not D.Opened then
         Data := [others => 0];
         Stat := Not_Open;
      elsif not Valid_Length (Data'Length) then
         Data := [others => 0];
         Stat := Invalid_Config;
      else
         Bus.Read (D.Port.all, D.Settings.Device_Address, Data, S);
         D.Last_Bus := S;
         Stat := To_Status (S);
      end if;
   end Read;

   overriding procedure Write_Read
     (D : in out Device;
      Write_Buffer : Byte_Array;
      Read_Buffer : out Byte_Array;
      Stat : out Keel.Device.Status)
   is
      S : Keel.Bus.I2C.Status;
   begin
      if not D.Opened then
         Read_Buffer := [others => 0];
         Stat := Not_Open;
      elsif not Valid_Length (Write_Buffer'Length)
        or else not Valid_Length (Read_Buffer'Length)
        or else Write_Buffer'Length + Read_Buffer'Length
                > Max_Transfer
      then
         Read_Buffer := [others => 0];
         Stat := Invalid_Config;
      else
         Bus.Write_Read
           (D.Port.all, D.Settings.Device_Address, Write_Buffer,
            Read_Buffer, S);
         D.Last_Bus := S;
         Stat := To_Status (S);
      end if;
   end Write_Read;
end Keel.Device.I2c.Bus_Adapter;
