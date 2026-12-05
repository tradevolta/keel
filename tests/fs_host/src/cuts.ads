--  SPDX-License-Identifier: Apache-2.0
--  The power cut the simulated flash and disk raise, and the small,
--  repeatable random numbers that decide what a cut leaves behind
with Interfaces; use Interfaces;

package Cuts is
   Power_Cut : exception;

   procedure Seed (S : Unsigned_32);
   function Next return Unsigned_32;
   function Below (N : Positive) return Natural is
     (Natural (Next mod Unsigned_32 (N)));
end Cuts;
