--  SPDX-License-Identifier: Apache-2.0
--  Everything Vol 2 Chapter 4 proves
with Keel.Audio.CIC;
with Keel.Audio.Level;
with Keel.Audio.Tone;
with Keel.Audio.Weighting;
with Keel.DMA.Ping_Pong;
with Keel.PIO.I2S_Out_Program;
with Keel.PIO.PDM_In_Program;

package Proved
  with SPARK_Mode
is
   pragma Elaborate_Body;
end Proved;
