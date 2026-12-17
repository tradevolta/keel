--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.SPI_Bus.Device_View
  with SPARK_Mode => Off
is
   No_Receipt : Keel.DMA.Receipt;

   function Back (S : Keel.Device.Status) return Keel.Status is
     (case S is
        when Ok => Keel.Ok,
        when In_Use => Keel.In_Use,
        when Not_Supported => Keel.Not_Supported,
        when others => Keel.Timeout);

   procedure Acquire
     (D : in out SPI_Handle'Class; Stat : out Keel.Status)
   is
      S : Keel.Device.Status;
   begin
      D.Acquire (S);
      Stat := Back (S);
   end Acquire;

   procedure Release (D : in out SPI_Handle'Class) is
      S : Keel.Device.Status;
   begin
      D.Release (S);
   end Release;

   procedure Write (D : in out SPI_Handle'Class; Data : Byte_Array) is
      S : Keel.Device.Status;
   begin
      D.Write (Data, S);
   end Write;

   procedure Exchange
     (D : in out SPI_Handle'Class; Data : in out Byte_Array)
   is
      S : Keel.Device.Status;
      Back_Data : Byte_Array (Data'Range);
   begin
      --  Transfer sends its write buffer as it is; Read would send
      --  zeros
      D.Transfer (Data, Back_Data, S);
      Data := Back_Data;
   end Exchange;

   procedure Start_Stream
     (D     : in out SPI_Handle'Class;
      From  : Keel.DMA.Region;
      Count : Positive;
      Stat  : out Keel.Status)
   is
      S : Keel.Device.Status;
   begin
      D.Start_Stream (From, Count, S);
      Stat := Back (S);
   end Start_Stream;

   procedure Finish_Stream
     (D : in out SPI_Handle'Class; Done : out Keel.DMA.Receipt)
   is
      S : Keel.Device.Status;
   begin
      D.Finish_Stream (Done, S);
      if S /= Ok then
         Done := No_Receipt;
      end if;
   end Finish_Stream;
end Keel.Device.SPI_Bus.Device_View;
