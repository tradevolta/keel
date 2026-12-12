--  SPDX-License-Identifier: Apache-2.0
--  The tests, one AUnit test case each
with AUnit;
with AUnit.Test_Cases;

package Keel_Tests is
   type Case_Type is new AUnit.Test_Cases.Test_Case with null record;

   overriding procedure Register_Tests (T : in out Case_Type);
   overriding function Name (T : Case_Type) return AUnit.Message_String;
end Keel_Tests;
