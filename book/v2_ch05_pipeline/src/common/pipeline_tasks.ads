--  SPDX-License-Identifier: Apache-2.0
--  The tasks: which core each runs on, at what priority, and when
--  they start. The bodies are each board's, as the cores differ.
with Keel.Exec.Jorvik;
with Task_Stats;

package Pipeline_Tasks is
   --  The tasks are created with the program but wait; Start lets
   --  them begin, once the sensors and the screen are set up
   procedure Start;

   type Info is record
      CPU        : Positive;
      Priority   : Natural;
      Period_Us  : Natural;
      Stats      : Keel.Exec.Jorvik.Statistics;
   end record;

   --  Sampler and Filter are periodic tasks; the console is the
   --  main program, which has no period and no statistics
   function Describe (Which : Task_Stats.Task_Name) return Info;
end Pipeline_Tasks;
