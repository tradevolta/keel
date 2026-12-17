--  SPDX-License-Identifier: Apache-2.0
--  A WIZnet W5500 on the Pico 2 W's SPI0, at library level: SCK GP18,
--  MOSI GP19, MISO GP16, CSn GP17, RSTn GP20 (the W5500-EVB-Pico's
--  pins; INTn GP21 is not used, the backend polls). The network
--  handle, the TCP stream to the broker, its buffers and the MQTT
--  client.
with Keel.Bus.SPI;
with Keel.Bus.SPI.RP2350;
with Keel.GPIO.RP2350;
with Keel.Device.SPI_Bus.Bus_Adapter;
with Keel.Net;
with Keel.Net.W5500;
with Keel.Net.TCP_Streams;
with Keel.Net.MQTT;

package Rig is
   package SPI renames Keel.Bus.SPI.RP2350;
   package GPIO renames Keel.GPIO.RP2350;

   package Spi_Sig is new Keel.Bus.SPI.Device_Signature
     (SPI.Device, SPI.Acquire, SPI.Release, SPI.Write, SPI.Exchange,
      SPI.Start_Stream, SPI.Finish_Stream);
   package On_Spi is new Keel.Device.SPI_Bus.Bus_Adapter (Spi_Sig);

   Chip   : aliased SPI.Device (SPI.SPI0, CS => 17);
   Handle : aliased On_Spi.Device (Chip'Access);
   Reset  : GPIO.Output_Pin (20);

   Net    : aliased Keel.Net.W5500.W5500_Handle (Handle'Access);
   Rx, Tx : aliased Keel.Net.Byte_Array := [0 .. 1023 => 0];
   Stream : Keel.Net.TCP_Streams.TCP_Stream (Net'Access);
   Client : Keel.Net.MQTT.Client
     (Keel.Net.MQTT.V_3_1_1, Rx_Size => 256, Tx_Size => 256,
      Max_Pending => 4);
end Rig;
