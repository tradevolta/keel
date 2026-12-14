--  SPDX-License-Identifier: Apache-2.0
--  v2_answers: work out the numbers in Volume 2's answers with Keel,
--  and fail if any disagrees with the appendix
with Ada.Command_Line;
with Answers_Ch01_04;
with Answers_Ch05_08;
with Report;

procedure V2_Answers is
begin
   Answers_Ch01_04.Run;
   Answers_Ch05_08.Run;
   if Report.Failures = 0 then
      Report.Say ("v2_answers: every answer agrees");
   else
      Report.Say ("v2_answers: " & Report.Img (Report.Failures)
                  & " answers disagree");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end V2_Answers;
