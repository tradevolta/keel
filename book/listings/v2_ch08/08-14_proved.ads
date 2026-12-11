--  SPDX-License-Identifier: Apache-2.0
--  Everything Vol 2 Chapter 8 proves, instantiated over the stub bus
with Keel.Drivers.SHT4x;
with Sampler;
with Stub_Bus;
with Window;

package Proved
  with SPARK_Mode
is
   package SHT is new Keel.Drivers.SHT4x (Stub_Bus.Sig);
   package Proven is new Sampler (Stub_Bus.Sig);
end Proved;
