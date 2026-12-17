--  SPDX-License-Identifier: Apache-2.0
--  The model chip on a Keel.Device SPI handle, the W5500 backend on
--  that, and the sockets' buffers, all at library level
with Keel.Bus.SPI;
with Keel.Device.SPI_Bus.Bus_Adapter;
with Keel.Net;
with Keel.Net.W5500;
with W5500_Model;

package Rig is
   package Sig is new Keel.Bus.SPI.Device_Signature
     (W5500_Model.Chip, W5500_Model.Acquire, W5500_Model.Release,
      W5500_Model.Write, W5500_Model.Exchange, W5500_Model.Start_Stream,
      W5500_Model.Finish_Stream);
   package On_Spi is new Keel.Device.SPI_Bus.Bus_Adapter (Sig);

   Chip   : aliased W5500_Model.Chip;
   Device : aliased On_Spi.Device (Chip'Access);
   Net    : Keel.Net.W5500.W5500_Handle (Device'Access);

   Rx1, Tx1, Rx2, Tx2 : aliased Keel.Net.Byte_Array := [0 .. 511 => 0];
   URx, UTx : aliased Keel.Net.Byte_Array := [0 .. 1023 => 0];
end Rig;
