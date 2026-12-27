--  SPDX-License-Identifier: Apache-2.0
with Keel.Bus.SPI;
with Keel.Device.SPI_Bus.Bus_Adapter;
with Keel.Device.GPIO;
with Keel.Device.GPIO.Fake;
with Keel.Net;
with Keel.Net.Coprocessor;
with Coprocessor_Model;

package Rig is
   package Sig is new Keel.Bus.SPI.Device_Signature
     (Coprocessor_Model.Chip, Coprocessor_Model.Acquire,
      Coprocessor_Model.Release, Coprocessor_Model.Write,
      Coprocessor_Model.Exchange, Coprocessor_Model.Start_Stream,
      Coprocessor_Model.Finish_Stream);
   package On_Spi is new Keel.Device.SPI_Bus.Bus_Adapter (Sig);

   Chip   : aliased Coprocessor_Model.Chip;
   Device : aliased On_Spi.Device (Chip'Access);
   Pins   : aliased Keel.Device.GPIO.Fake.Controller (Last => 4);
   Ready  : aliased Keel.Device.GPIO.GPIO_Pin;
   Net    : Keel.Net.Coprocessor.Coprocessor_Handle
     (Device'Access, Ready'Access);

   Rx1, Tx1, Rx2, Tx2 : aliased Keel.Net.Byte_Array := [0 .. 511 => 0];
   URx, UTx : aliased Keel.Net.Byte_Array := [0 .. 1023 => 0];

   procedure Sync_Ready;
end Rig;
