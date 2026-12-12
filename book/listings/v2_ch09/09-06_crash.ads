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
