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
        (S : Keel.Exec.Schedule.State;
         Run : Keel.Time.Time_Span;
         Late : Keel.Time.Time_Span := 0) is
      begin
         Stats.Releases := S.Releases;
         Stats.Overruns := S.Overruns;
         Stats.Last_Run := Run;
         if Run > Stats.Longest_Run then
            Stats.Longest_Run := Run;
         end if;
         Stats.Last_Late := Late;
         if Late < Stats.Least_Late then
            Stats.Least_Late := Late;
         end if;
         if Late > Stats.Most_Late then
            Stats.Most_Late := Late;
         end if;
      end Record_Run;

      procedure Clear is
      begin
         Stats.Longest_Run := 0;
         Stats.Least_Late := Keel.Time.Time_Span'Last;
         Stats.Most_Late := 0;
      end Clear;

      function Get return Statistics is (Stats);
   end Ledger;
end Keel.Exec.Jorvik;
