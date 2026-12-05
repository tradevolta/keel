--  SPDX-License-Identifier: Apache-2.0
--  Timing: response-time analysis for fixed priorities on one
--  core. A task's worst response is its own cost, its blocking and
--  the cost of every higher-priority release in the meantime:
--  R = C + B + sum over higher j of ceiling (R / T_j) * C_j, solved
--  by iterating from R = C + B. Times in microseconds; tasks in
--  priority order, the highest first.
package Timing is
   subtype Name is String (1 .. 10);

   type Job is record
      Called : Name;
      Cost : Positive;
      Period : Positive;
      Deadline : Positive;
      Blocking : Natural := 0;
   end record;

   type Job_Set is array (Positive range <>) of Job;

   --  The worst response of S (I), or 0 if it passes its deadline
   function Response (S : Job_Set; I : Positive) return Natural
     with Pre => I in S'Range;

   --  Utilisation in tenths of a percent
   function Load (S : Job_Set) return Natural;

   --  Liu and Layland: n tasks with deadlines at their periods are
   --  schedulable if the load is at most n (2 ** (1 / n) - 1)
   function Bound (N : Positive) return Natural;
end Timing;
