--  SPDX-License-Identifier: Apache-2.0
package body Keel.IO.Gestures
  with SPARK_Mode
is
   use type Keel.Time.Time_Span;

   procedure Push (S : in out State; E : Event)
     with Post => S.Last = S.Last'Old and then S.Down = S.Down'Old
                  and then S.Down_At = S.Down_At'Old
                  and then S.Released_At = S.Released_At'Old
                  and then S.Lost >= S.Lost'Old
   is
   begin
      if S.Count < Max_Queued then
         S.Queue (S.Head + Slot (S.Count)) := E;
         S.Count := S.Count + 1;
      elsif S.Lost < Natural'Last then
         S.Lost := S.Lost + 1;
      end if;
   end Push;

   procedure Reset
     (S       : out State;
      T       : Timing;
      Pressed : Boolean;
      Now     : Keel.Time.Time) is
   begin
      S := (Times       => T,
            Last        => Now,
            Down        => Pressed,
            Down_At     => Now,
            Hold_Sent   => False,
            Click_Due   => False,
            Released_At => Now,
            Queue       => [others => (None, 0, 0)],
            Head        => 0,
            Count       => 0,
            Lost        => 0);
   end Reset;

   procedure Step
     (S       : in out State;
      Pressed : Boolean;
      Now     : Keel.Time.Time) is
   begin
      --  A click whose window passed with no new press is certain
      if S.Click_Due
        and then not S.Down
        and then Now - S.Released_At >= S.Times.Double_Click
      then
         Push (S, (Click, S.Released_At, 0));
         S.Click_Due := False;
      end if;

      if Pressed and then not S.Down then
         S.Down := True;
         S.Down_At := Now;
         S.Hold_Sent := False;
         Push (S, (Pressed, Now, 0));
      elsif S.Down and then not Pressed then
         S.Down := False;
         Push (S, (Released, Now, Now - S.Down_At));
         if S.Hold_Sent then
            null;
         elsif S.Click_Due then
            Push (S, (Double_Click, Now, 0));
            S.Click_Due := False;
         else
            S.Click_Due := True;
            S.Released_At := Now;
         end if;
      end if;

      if S.Down
        and then not S.Hold_Sent
        and then Now - S.Down_At >= S.Times.Long_Press
      then
         --  A hold ends any double click: the first click stands
         if S.Click_Due then
            Push (S, (Click, S.Released_At, 0));
            S.Click_Due := False;
         end if;
         S.Hold_Sent := True;
         Push (S, (Hold, Now, Now - S.Down_At));
      end if;

      S.Last := Now;
   end Step;

   procedure Next (S : in out State; E : out Event) is
   begin
      if S.Count = 0 then
         E := (None, S.Last, 0);
      else
         E := S.Queue (S.Head);
         S.Head := S.Head + 1;
         S.Count := S.Count - 1;
      end if;
   end Next;
end Keel.IO.Gestures;
