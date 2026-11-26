--  SPDX-License-Identifier: Apache-2.0
--  An SPI device and a clock that only count, so that the MCP2515
--  driver can be instantiated and proved
with Keel.Bus.SPI;
with Keel.DMA;
with Keel.Time;
with Keel.Drivers.MCP2515;

package Stub_SPI
  with SPARK_Mode
is
   use Keel;
   use Keel.Bus.SPI;

   type Device is limited record
      Calls : Natural := 0;
   end record;
   procedure Acquire (D : in out Device; Stat : out Status);
   procedure Release (D : in out Device);
   procedure Write (D : in out Device; Data : Byte_Array);
   procedure Exchange (D : in out Device; Data : in out Byte_Array);
   procedure Start_Stream
     (D     : in out Device;
      From  : Keel.DMA.Region;
      Count : Positive;
      Stat  : out Status);
   procedure Finish_Stream (D : in out Device; Done : out DMA.Receipt);

   Now : Time.Time := 0;
   function Clock return Time.Time
     with Global => (Input => Now);
   procedure Wait_Until (Deadline : Time.Time)
     with Global => (In_Out => Now);

   package Link is new Device_Signature
     (Device, Acquire, Release, Write, Exchange, Start_Stream,
      Finish_Stream);
   package Timer is new Time.Clock_Signature (Clock, Wait_Until);
   package Controller is new Drivers.MCP2515 (Link, Timer);
end Stub_SPI;
