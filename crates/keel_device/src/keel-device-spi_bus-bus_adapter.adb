--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.SPI_Bus.Bus_Adapter
  with SPARK_Mode => Off
is
   procedure Open
     (D : in out Device;
      Want : Settings;
      Stat : out Keel.Device.Status) is
   begin
      if D.Opened then
         Stat := In_Use;
      elsif not Is_Supported (Want) then
         Stat := Not_Supported;
      else
         D.Config := Want;
         D.Opened := True;
         Stat := Ok;
      end if;
   end Open;

   procedure Close (D : in out Device) is
   begin
      D.Opened := False;
   end Close;

   --  Take the bus for D
   procedure Take (D : in out Device; Stat : out Keel.Device.Status)
   is
      S : Keel.Status;
   begin
      if not D.Opened then
         Stat := Not_Open;
         return;
      end if;
      Bus.Acquire (D.Port.all, S);
      Stat :=
        (case S is
           when Keel.Ok => Ok,
           when Keel.In_Use => In_Use,
           when Keel.Not_Supported => Not_Supported,
           when Keel.Timeout => Io_Error);
   end Take;

   overriding procedure Write
     (D : in out Device;
      Data : Byte_Array;
      Stat : out Keel.Device.Status) is
   begin
      if D.Opened and then Data'Length = 0 then
         Stat := Invalid_Config;
         return;
      end if;
      Take (D, Stat);
      if Stat = Ok then
         Bus.Write (D.Port.all, Data);
         Bus.Release (D.Port.all);
      end if;
   end Write;

   overriding procedure Read
     (D : in out Device;
      Data : out Byte_Array;
      Stat : out Keel.Device.Status) is
   begin
      Data := [others => 0];
      if D.Opened and then Data'Length = 0 then
         Stat := Invalid_Config;
         return;
      end if;
      Take (D, Stat);
      if Stat = Ok then
         Bus.Exchange (D.Port.all, Data);
         Bus.Release (D.Port.all);
      end if;
   end Read;

   overriding procedure Transfer
     (D : in out Device;
      Write_Buffer : Byte_Array;
      Read_Buffer : out Byte_Array;
      Stat : out Keel.Device.Status) is
   begin
      Read_Buffer := [others => 0];
      if D.Opened
        and then (Write_Buffer'Length = 0
                  or else Write_Buffer'Length /= Read_Buffer'Length)
      then
         Stat := Invalid_Config;
         return;
      end if;
      Take (D, Stat);
      if Stat = Ok then
         Read_Buffer := Write_Buffer;
         Bus.Exchange (D.Port.all, Read_Buffer);
         Bus.Release (D.Port.all);
      end if;
   end Transfer;
end Keel.Device.SPI_Bus.Bus_Adapter;
