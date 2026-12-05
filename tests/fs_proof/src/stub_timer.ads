--  SPDX-License-Identifier: Apache-2.0
--  A clock that never moves, for instantiating drivers that wait
with Keel.Time; use Keel.Time;

package Stub_Timer
  with SPARK_Mode
is
   function Clock return Time is (0);
   procedure Wait_Until (Deadline : Time) is null;
   package Sig is new Clock_Signature (Clock, Wait_Until);
end Stub_Timer;
