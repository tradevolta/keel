procedure Width
  (Window : Window_Ms; Us : out Natural; Found : out Boolean)
is
   Stop : constant Keel.Time.Time := Now + Milliseconds (Window);
   Rise : Keel.Time.Time;
begin
   Us := 0;
   Found := False;
   --  A pulse already under way is not a whole one
   while Get (Pulse_In) = High loop
      if Now >= Stop then
         return;
      end if;
   end loop;
   while Get (Pulse_In) = Low loop
      if Now >= Stop then
         return;
      end if;
   end loop;
   Rise := Now;
   while Get (Pulse_In) = High loop
      if Now >= Stop then
         return;
      end if;
   end loop;
   Us := Natural (Now - Rise);
   Found := True;
end Width;
