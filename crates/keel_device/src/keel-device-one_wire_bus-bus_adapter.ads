--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.One_Wire_Bus.Bus_Adapter (experimental): a
--  One_Wire_Handle on any bus that matches Keel.OneWire.Bus_Signature:
--  Keel.OneWire.RP2350 (a PIO state machine times the slots),
--  Keel.OneWire.Bit_Bang (the processor does), or Keel.OneWire.Fake
--  on the host. The handle borrows the bus, which must already be
--  open (the RP2350 bus's Open loads its PIO program) and must
--  outlive the handle. Open is new OneWireHost (); Close is Dispose.
with Keel.OneWire;

generic
   with package Wire is new Keel.OneWire.Bus_Signature (<>);
package Keel.Device.One_Wire_Bus.Bus_Adapter
  with SPARK_Mode => Off
is
   type Host (Port : not null access Wire.Bus) is
     new One_Wire_Handle with private;

   --  In_Use: the handle was already opened
   procedure Open (H : in out Host; Stat : out Keel.Device.Status);
   procedure Close (H : in out Host);

   overriding procedure Reset
     (H : in out Host; Present : out Boolean;
      Stat : out Keel.Device.Status);
   overriding procedure Touch_Bit
     (H : in out Host; Bit : Boolean; Got : out Boolean;
      Stat : out Keel.Device.Status);
private
   type Host (Port : not null access Wire.Bus) is
     new One_Wire_Handle with null record;
end Keel.Device.One_Wire_Bus.Bus_Adapter;
