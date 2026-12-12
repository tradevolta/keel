--  SPDX-License-Identifier: Apache-2.0
with Keel.GPIO;        use Keel.GPIO;
with Keel.GPIO.RP2350; use Keel.GPIO.RP2350;
with Keel.Time;        use Keel.Time;
with Keel.Time.Bare;

package body Probes is
   Edges_In : Input_Pin (2);
   Pulse_In : Input_Pin (3);
   Drive_Out : Output_Pin (4);
   Pulse_Out : Output_Pin (5);

   procedure Open (Stat : out Status) is
   begin
      Claim (Edges_In, (Bias => Pull_Down), Stat);
      if Stat = Ok then
         Claim (Pulse_In, (Bias => Pull_Down), Stat);
      end if;
      if Stat = Ok then
         Claim (Drive_Out, (Initial => Low, others => <>), Stat);
      end if;
      if Stat = Ok then
         Claim (Pulse_Out, (Initial => Low, others => <>), Stat);
      end if;
   end Open;

   function Now return Keel.Time.Time renames Keel.Time.Bare.Clock;

   function Count (Window : Window_Ms) return Natural is
      Stop : constant Keel.Time.Time := Now + Milliseconds (Window);
      Last : Keel.GPIO.Level := Get (Edges_In);
      N : Natural := 0;
   begin
      while Now < Stop loop
         declare
            L : constant Keel.GPIO.Level := Get (Edges_In);
         begin
            if L = High and then Last = Low then
               N := N + 1;
            end if;
            Last := L;
         end;
      end loop;
      return N;
   end Count;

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

   function Level (Pin : Natural) return Boolean is
     ((if Pin = 2 then Get (Edges_In) else Get (Pulse_In)) = High);

   procedure Drive (High : Boolean) is
   begin
      Set (Drive_Out, (if High then Keel.GPIO.High else Low));
   end Drive;

   procedure Pulse (Us : Pulse_Us) is
      Stop : Keel.Time.Time;
   begin
      Set (Pulse_Out, High);
      Stop := Now + Microseconds (Us);
      while Now < Stop loop
         null;
      end loop;
      Set (Pulse_Out, Low);
   end Pulse;
end Probes;
