--  SPDX-License-Identifier: Apache-2.0
--  Volume 2, Chapter 9, exercises 2 and 3, as AUnit routines
with AUnit;
with AUnit.Test_Cases;

package Answer_Tests is
   type Case_Type is new AUnit.Test_Cases.Test_Case with null record;

   overriding procedure Register_Tests (T : in out Case_Type);
   overriding function Name (T : Case_Type) return AUnit.Message_String;
end Answer_Tests;
