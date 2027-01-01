--  SPDX-License-Identifier: Apache-2.0
--  Keel.BLE.CYW43 (experimental): HCI transport for the Pico 2 W
--  CYW43439. Open powers the chip, loads the Wi-Fi+BT firmware and
--  the Bluetooth patch blob, and exposes H4 packets. Not run on
--  hardware in this spike.
with Keel.BLE.Transport;

package Keel.BLE.CYW43 is

   type CYW43_Handle is
     new Keel.BLE.Transport.Transport_Handle with private;

   overriding procedure Open
     (T : in out CYW43_Handle; Stat : out BLE_Status);
   overriding procedure Close
     (T : in out CYW43_Handle; Stat : out BLE_Status);
   overriding procedure Send
     (T : in out CYW43_Handle; Packet : Byte_Array; Stat : out BLE_Status);
   overriding procedure Receive
     (T : in out CYW43_Handle; Packet : out Byte_Array; Got : out Natural;
      Stat : out BLE_Status);
   overriding procedure Service
     (T : in out CYW43_Handle; Stat : out BLE_Status);

private
   type CYW43_Handle is
     new Keel.BLE.Transport.Transport_Handle with null record;
end Keel.BLE.CYW43;
