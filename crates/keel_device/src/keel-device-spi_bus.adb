--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.SPI_Bus
  with SPARK_Mode => Off
is
   --  A receipt that covers nothing
   No_Receipt : Keel.DMA.Receipt;
   procedure Write_Byte
     (D : in out SPI_Handle'Class; Value : Byte;
      Stat : out Keel.Device.Status) is
   begin
      D.Write ([Value], Stat);
   end Write_Byte;

   procedure Read_Byte
     (D : in out SPI_Handle'Class; Value : out Byte;
      Stat : out Keel.Device.Status)
   is
      B : Byte_Array (0 .. 0);
   begin
      D.Read (B, Stat);
      Value := B (0);
   end Read_Byte;

   procedure Acquire
     (D : in out SPI_Handle; Stat : out Keel.Device.Status) is
   begin
      Stat := (if D.Opened then Not_Supported else Not_Open);
   end Acquire;

   procedure Release
     (D : in out SPI_Handle; Stat : out Keel.Device.Status) is
      pragma Unreferenced (D);
   begin
      Stat := Not_Supported;
   end Release;

   function Is_Held (D : SPI_Handle'Class) return Boolean is (D.Held);

   procedure Start_Stream
     (D : in out SPI_Handle;
      From : Keel.DMA.Region;
      Count : Positive;
      Stat : out Keel.Device.Status)
   is
      pragma Unreferenced (From, Count);
   begin
      Stat := (if D.Opened then Not_Supported else Not_Open);
   end Start_Stream;

   procedure Finish_Stream
     (D : in out SPI_Handle;
      Done : out Keel.DMA.Receipt;
      Stat : out Keel.Device.Status)
   is
      pragma Unreferenced (D);
   begin
      Done := No_Receipt;
      Stat := Not_Supported;
   end Finish_Stream;

   function Is_Streaming (D : SPI_Handle'Class) return Boolean is
     (D.Streaming);

   function Settings_Of
     (D : SPI_Handle'Class) return Settings
   is (D.Config);

   function Is_Open (D : SPI_Handle'Class) return Boolean is
     (D.Opened);
end Keel.Device.SPI_Bus;
