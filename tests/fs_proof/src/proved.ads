--  SPDX-License-Identifier: Apache-2.0
--  Everything Vol 2 Chapter 7 proves, instantiated over the stub flash
with Keel.Drivers.EEPROM_24LC;
with Keel.FS.KV;
with Stub_Bus;
with Stub_Flash;
with Stub_Timer;

package Proved
  with SPARK_Mode
is
   package KV is new Keel.FS.KV (Stub_Flash.Sig);
   package EEPROM is new Keel.Drivers.EEPROM_24LC
     (Stub_Bus.Sig, Stub_Timer.Sig);
end Proved;
