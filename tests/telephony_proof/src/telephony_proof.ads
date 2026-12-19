--  SPDX-License-Identifier: Apache-2.0
--  A library-only proof target: instantiate the bounded reader.
with Keel.Telephony.Line_Reader;
package Telephony_Proof
  with SPARK_Mode
is
   package Lines is new Keel.Telephony.Line_Reader (Max_Line => 256);
end Telephony_Proof;
