--  SPDX-License-Identifier: Apache-2.0
package body Keel.Button
  with SPARK_Mode => Off
is
   use Keel.GPIO;
   use Keel.Time;

   procedure Push
     (B : in out Button;
      E : Keel.Button.Event)
   is
   begin
      if B.Count < Max_Events then
         B.Events (B.Tail) := E;
         B.Tail := B.Tail + 1;
         B.Count := B.Count + 1;
      end if;
   end Push;

   procedure Pop
     (B     : in out Button;
      Now   : Keel.Time.Time;
      Event : out Keel.Button.Event)
   is
   begin
      if B.Count = 0 then
         Event := (Kind => None, Stamp => Now, Duration => 0);
      else
         Event := B.Events (B.Head);
         B.Head := B.Head + 1;
         B.Count := B.Count - 1;
      end if;
   end Pop;

   procedure Initialize
     (B      : out Button;
      Config : Configuration := Default_Configuration)
   is
   begin
      B.Config := Config;
      B.Initialized := False;
      B.Raw := High;
      B.Stable := High;
      B.Candidate := High;
      B.Candidate_Since := Zero;
      B.Pressed := False;
      B.Press_At := Zero;
      B.Long_Fired := False;
      B.Last_Release_At := Zero;
      B.Have_Release := False;
      B.Pending_Click := False;
      B.Pending_At := Zero;
      B.Events := [others => (Kind => None, Stamp => 0, Duration => 0)];
      B.Head := 0;
      B.Tail := 0;
      B.Count := 0;
   end Initialize;

   procedure Poll
     (B     : in out Button;
      L     : in out Keel.IO.Line;
      Now   : Keel.Time.Time;
      Event : out Keel.Button.Event)
   is
      S : Keel.Status;
   begin
      Event := (Kind => None, Stamp => Now, Duration => 0);

      Keel.IO.Read (L, B.Raw, S);
      if S /= Keel.Ok then
         return;
      end if;

      if not B.Initialized then
         B.Stable := B.Raw;
         B.Candidate := B.Raw;
         B.Candidate_Since := Now;
         B.Pressed := Is_Active (B.Raw, B.Config.Polarity);
         B.Press_At := Now;
         B.Long_Fired := False;
         B.Initialized := True;
         return;
      end if;

      --  Debounce: a new raw level must remain stable for Debounce.
      if B.Raw /= B.Candidate then
         B.Candidate := B.Raw;
         B.Candidate_Since := Now;
      elsif B.Raw /= B.Stable
        and then Now - B.Candidate_Since >= B.Config.Debounce
      then
         B.Stable := B.Raw;

         if Is_Active (B.Stable, B.Config.Polarity) then
            --  A new press closes the double-click window for the
            --  preceding click only after that window has expired.
            if B.Pending_Click
              and then Now - B.Pending_At >= B.Config.Double_Click
            then
               Push (B, (Kind     => Click,
                         Stamp    => B.Pending_At,
                         Duration => 0));
               B.Pending_Click := False;
               B.Have_Release := False;
            end if;

            B.Pressed := True;
            B.Press_At := Now;
            B.Long_Fired := False;
            Push (B, (Kind => Pressed, Stamp => Now, Duration => 0));

         else
            B.Pressed := False;
            Push (B, (Kind     => Released,
                      Stamp    => Now,
                      Duration => Now - B.Press_At));

            if B.Long_Fired then
               B.Pending_Click := False;
               B.Have_Release := False;
            elsif B.Have_Release
              and then Now - B.Last_Release_At <= B.Config.Double_Click
            then
               Push (B, (Kind => Double_Click, Stamp => Now, Duration => 0));
               B.Pending_Click := False;
               B.Have_Release := False;
            else
               B.Pending_Click := True;
               B.Pending_At := Now;
               B.Have_Release := True;
               B.Last_Release_At := Now;
            end if;
         end if;
      end if;

      --  A hold is emitted once per press, after the hold threshold.
      if B.Pressed
        and then not B.Long_Fired
        and then Now - B.Press_At >= B.Config.Long_Press
      then
         B.Long_Fired := True;
         Push (B, (Kind     => Hold,
                   Stamp    => Now,
                   Duration => Now - B.Press_At));
      end if;

      --  A single click is only certain after the double-click window.
      if B.Pending_Click
        and then Now - B.Pending_At >= B.Config.Double_Click
      then
         Push (B, (Kind     => Click,
                   Stamp    => B.Pending_At,
                   Duration => 0));
         B.Pending_Click := False;
         B.Have_Release := False;
      end if;

      Pop (B, Now, Event);
   end Poll;

   function Is_Pressed (B : Button) return Boolean is
     (B.Pressed);

   function Is_Down (B : Button) return Boolean is
     (Is_Active (B.Raw, B.Config.Polarity));

   function Held_For
     (B   : Button;
      Now : Keel.Time.Time) return Keel.Time.Time_Span
   is
   begin
      if B.Pressed and then Now >= B.Press_At then
         return Now - B.Press_At;
      else
         return 0;
      end if;
   end Held_For;

end Keel.Button;
