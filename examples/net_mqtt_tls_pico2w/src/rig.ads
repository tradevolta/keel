--  SPDX-License-Identifier: Apache-2.0
--  Pico 2 W CYW43 link, lwIP, TLS and MQTT at library level.
with Keel.Net;
with Keel.Net.CYW43;
with Keel.Net.LWIP;
with Keel.Net.TCP_Streams;
with Keel.Net.TLS;
with Keel.Net.MQTT;

package Rig is
   Link   : aliased Keel.Net.CYW43.CYW43_Handle;
   Net    : aliased Keel.Net.LWIP.LWIP_Handle (Link'Access);
   Rx, Tx : aliased Keel.Net.Byte_Array := [0 .. 2047 => 0];
   Stream : aliased Keel.Net.TCP_Streams.TCP_Stream (Net'Access);
   TLS    : Keel.Net.TLS.TLS_Stream (Stream'Access);
   Client : Keel.Net.MQTT.Client
     (Keel.Net.MQTT.V_3_1_1, Rx_Size => 256, Tx_Size => 256,
      Max_Pending => 4);

   procedure Entropy
     (Data : out Keel.Net.Byte_Array; Stat : out Keel.Net.Net_Status);
end Rig;
