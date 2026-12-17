--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.SPI_Bus.Bus_Adapter
  with SPARK_Mode => Off
is
   No_Receipt : Keel.DMA.Receipt;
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

   procedure Close (D : in out Device) is
      S : Keel.Device.Status;
   begin
      if D.Held then
         Release (D, S);
      end if;
      D.Opened := False;
   end Close;

   overriding procedure Acquire
     (D : in out Device; Stat : out Keel.Device.Status) is
   begin
      if D.Held then
         Stat := In_Use;
         return;
      end if;
      Take (D, Stat);
      D.Held := Stat = Ok;
   end Acquire;

   overriding procedure Release
     (D : in out Device; Stat : out Keel.Device.Status) is
   begin
      if not D.Held then
         Stat := Not_Supported;
         return;
      end if;
      if D.Streaming then
         --  Finish the stream first; the chip select stays
         Stat := In_Use;
         return;
      end if;
      Bus.Release (D.Port.all);
      D.Held := False;
      Stat := Ok;
   end Release;

   overriding procedure Start_Stream
     (D : in out Device;
      From : Keel.DMA.Region;
      Count : Positive;
      Stat : out Keel.Device.Status)
   is
      S : Keel.Status;
   begin
      if not D.Opened then
         Stat := Not_Open;
      elsif not D.Held or else D.Streaming then
         Stat := Invalid_Config;
      else
         Bus.Start_Stream (D.Port.all, From, Count, S);
         Stat :=
           (case S is
              when Keel.Ok => Ok,
              when Keel.In_Use => In_Use,
              when Keel.Not_Supported => Not_Supported,
              when Keel.Timeout => Io_Error);
         D.Streaming := Stat = Ok;
      end if;
   end Start_Stream;

   overriding procedure Finish_Stream
     (D : in out Device;
      Done : out Keel.DMA.Receipt;
      Stat : out Keel.Device.Status) is
   begin
      if not D.Streaming then
         Done := No_Receipt;
         Stat := Invalid_Config;
         return;
      end if;
      Bus.Finish_Stream (D.Port.all, Done);
      D.Streaming := False;
      Stat := Ok;
   end Finish_Stream;


   overriding procedure Write
     (D : in out Device;
      Data : Byte_Array;
      Stat : out Keel.Device.Status) is
   begin
      if D.Opened and then Data'Length = 0 then
         Stat := Invalid_Config;
         return;
      end if;
      if D.Held then
         Bus.Write (D.Port.all, Data);
         Stat := Ok;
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
      if D.Held then
         Bus.Exchange (D.Port.all, Data);
         Stat := Ok;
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
      if D.Held then
         Read_Buffer := Write_Buffer;
         Bus.Exchange (D.Port.all, Read_Buffer);
         Stat := Ok;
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
