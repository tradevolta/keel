--  SPDX-License-Identifier: Apache-2.0
--  A NOR flash on the host: Erase sets a sector to 0xFF and Program
--  can only clear bits. Budget counts the units programmed and the
--  sectors erased that power lasts for; at zero, the operation under
--  way is left half done, at random, and Cuts.Power_Cut is raised.
with Keel;       use Keel;
with Keel.Flash; use Keel.Flash;

generic
   Sector_Size : Positive;
   Sectors     : Positive;
package Sim_Flash is
   subtype Memory is Byte_Array (0 .. Sector_Size * Sectors - 1);
   Mem : Memory := [others => 0];

   --  -1: power never fails
   Budget : Integer := -1;

   --  Units programmed and sectors erased, all told
   Spent : Natural := 0;

   --  Units programmed that weren't erased: the store must never
   --  do it, since the STM32G4 refuses (RM0440, 3.3.7)
   Overwrites : Natural := 0;
   Erases     : array (0 .. Sectors - 1) of Natural := [others => 0];

   procedure Read (Offset : Natural; Data : out Byte_Array);
   procedure Program (Offset : Natural; Data : Byte_Array;
                      Stat : out Status);
   procedure Erase (S : Natural; Stat : out Status);

   --  Fill with what a new chip might hold: anything
   procedure Scramble;
end Sim_Flash;
