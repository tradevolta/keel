--  SPDX-License-Identifier: Apache-2.0
package body Keel.Sync.Double_Buffer
  with SPARK_Mode
is
   procedure Publish (S : in out State; Swapped : out Boolean) is
   begin
      Swapped := not S.Reading;
      S.Written := S.Written + 1;
      if S.Reading then
         S.Lost := S.Lost + 1;
      else
         if S.Fresh then
            S.Lost := S.Lost + 1;
         end if;
         S.Front := Back (S);
         S.Fresh := True;
      end if;
   end Publish;

   procedure Acquire (S : in out State; Got : out Boolean) is
   begin
      Got := S.Fresh;
      if Got then
         S.Taken := S.Taken + 1;
         S.Fresh := False;
         S.Reading := True;
      end if;
   end Acquire;

   procedure Release (S : in out State) is
   begin
      S.Reading := False;
   end Release;
end Keel.Sync.Double_Buffer;
