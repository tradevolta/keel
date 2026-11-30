--  SPDX-License-Identifier: Apache-2.0
package body Keel.Exec.Jorvik is
   use type Keel.Time.Time_Span;

   protected body Ledger is
      procedure Open is
      begin
         Opened := True;
      end Open;

      entry Wait_Open when Opened is
      begin
         null;
      end Wait_Open;

      procedure Record_Run
        (S : Keel.Exec.Schedule.State; Run : Keel.Time.Time_Span) is
      begin
         Stats.Releases := S.Releases;
         Stats.Overruns := S.Overruns;
         Stats.Last_Run := Run;
         if Run > Stats.Longest_Run then
            Stats.Longest_Run := Run;
         end if;
      end Record_Run;

      function Get return Statistics is (Stats);
   end Ledger;
end Keel.Exec.Jorvik;
