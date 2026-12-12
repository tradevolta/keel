--  SPDX-License-Identifier: Apache-2.0
--  What the proved code calls: a line printer and a flash region,
--  each free to do anything its contract allows
with Keel;       use Keel;
with Keel.Flash; use Keel.Flash;

package Stubs
  with SPARK_Mode
is
   procedure Put_Line (Line : String)
     with Global => null;

   procedure Read (Offset : Natural; Data : out Byte_Array)
     with Global => null, Always_Terminates;
   procedure Program
     (Offset : Natural; Data : Byte_Array; Stat : out Status)
     with Global => null;
   procedure Erase (S : Natural; Stat : out Status)
     with Global => null;

   package Region is new Keel.Flash.Region_Signature
     (4_096, 1, Read, Program, Erase);
end Stubs;
