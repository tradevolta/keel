--  SPDX-License-Identifier: Apache-2.0
--  The control task, the only one: at library level, as Jorvik
--  wants, and on the one core
with Keel.Exec.Jorvik;

package Loop_Task is
   procedure Start;
   function Statistics return Keel.Exec.Jorvik.Statistics;
end Loop_Task;
