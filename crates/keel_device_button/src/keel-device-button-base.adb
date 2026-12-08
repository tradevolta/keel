--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.Button.Base
  with SPARK_Mode
is
   procedure Reset (S : out State; Now : Keel.Time.Time) is
   begin
      S := (Pressed      => False,
            Holding      => False,
            Down_At      => Now,
            Counting     => False,
            Last_Release => Now,
            Last         => Now);
   end Reset;

   procedure Update
     (S       : in out State;
      Config  : Settings;
      Pressed : Boolean;
      Now     : Keel.Time.Time;
      Events  : out Event_Set) is
   begin
      Events := No_Events;

      if Pressed and then not S.Pressed then
         S.Pressed := True;
         S.Down_At := Now;
         Events (Button_Down) := True;
      end if;

      --  Holding starts once, while held or on the poll that sees
      --  the release (a hold the polls were too slow to catch)
      if S.Pressed
        and then Config.Holding_Enabled
        and then not S.Holding
        and then Now - S.Down_At >= Config.Holding
      then
         S.Holding := True;
         Events (Holding_Started) := True;
      end if;

      if not Pressed and then S.Pressed then
         S.Pressed := False;
         Events (Button_Up) := True;
         Events (Press) := True;
         if S.Holding and then Config.Holding_Enabled then
            Events (Holding_Completed) := True;
         end if;
         S.Holding := False;
         if Config.Double_Press_Enabled then
            if S.Counting
              and then Now - S.Last_Release <= Config.Double_Press
            then
               Events (Double_Press) := True;
               S.Counting := False;
            else
               S.Counting := True;
            end if;
            S.Last_Release := Now;
         end if;
      end if;

      S.Last := Now;
   end Update;
end Keel.Device.Button.Base;
