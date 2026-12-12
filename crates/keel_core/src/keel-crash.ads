--  SPDX-License-Identifier: Apache-2.0
--  Keel.Crash: what a crash dump keeps. Where the program was: the
--  stacked PC, LR and xPSR, and Frame, the stacked frame's address.
--  Why: the fault status and address registers, which Keel.Faults
--  decodes. And Breadcrumb, the last value the program left in
--  Keel.Startup.Breadcrumb. The startup code uses it, so it needs no
--  elaboration.
with Interfaces;

package Keel.Crash
  with Pure, SPARK_Mode, No_Elaboration_Code_All
is
   subtype Word is Interfaces.Unsigned_32;

   type Dump is record
      PC, LR, xPSR, Frame : Word := 0;
      CFSR, HFSR, MMFAR, BFAR : Word := 0;
      Breadcrumb : Word := 0;
   end record;
end Keel.Crash;
