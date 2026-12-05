--  SPDX-License-Identifier: Apache-2.0
--  A 24LC32A behind a fake I2C controller: a page latch that wraps
--  at the page's end as the chip does, and 5 ms of refusing its
--  address after each write
with Keel.Bus.I2C; use Keel.Bus.I2C;
with Keel.Time;

package Model_24LC is
   Memory : Byte_Array (0 .. 4_095) := [others => 16#FF#];
   Present : Boolean := True;
   Page_Writes : Natural := 0;
   Refusals : Natural := 0;

   type Controller is limited null record;
   Port : Controller;

   procedure Write
     (Bus : in out Controller; To : Device_Address; Data : Byte_Array;
      Stat : out Status);
   procedure Read
     (Bus : in out Controller; From : Device_Address;
      Data : out Byte_Array; Stat : out Status);
   procedure Write_Read
     (Bus : in out Controller; To : Device_Address;
      Command : Byte_Array; Data : out Byte_Array; Stat : out Status);
   package Sig is new Controller_Signature
     (Controller, Write, Read, Write_Read);

   --  Each look moves the clock 100 us on
   function Clock return Keel.Time.Time;
   procedure Wait_Until (Deadline : Keel.Time.Time);
   package Timer is new Keel.Time.Clock_Signature (Clock, Wait_Until);
end Model_24LC;
