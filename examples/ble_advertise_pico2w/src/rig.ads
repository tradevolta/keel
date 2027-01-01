--  SPDX-License-Identifier: Apache-2.0
with Keel.BLE.CYW43;
with Keel.BLE.Peripheral;

package Rig is
   Radio : aliased Keel.BLE.CYW43.CYW43_Handle;
   Per   : Keel.BLE.Peripheral.Peripheral_Handle (Radio'Access);
end Rig;
