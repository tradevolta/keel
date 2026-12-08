--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.LED (experimental): an LED binding, laid out like a
--  nanoFramework Iot.Device binding: the logic here, pure and proved;
--  Keel.Device.LED.Gpio drives it on any controller's pin.
--
--  The Blinker below is the blink logic with no pin: start it with
--  a period and a duty, and give it the time on every poll; it says
--  whether the LED should be lit. A poll that comes late advances
--  one phase, keeping the cadence, or, if a whole phase went by
--  unseen, starts the next phase at the poll.
with Keel.Time;

package Keel.Device.LED
  with Pure, SPARK_Mode
is
   use type Keel.Time.Time;
   use type Keel.Time.Time_Span;

   --  On time as a percentage of the period
   subtype Percent is Positive range 1 .. 99;

   --  2 us to an hour
   subtype Blink_Period is
     Keel.Time.Time_Span range 2 .. 3_600_000_000;

   type Blinker is private;

   function Valid (B : Blinker) return Boolean;
   function Is_Running (B : Blinker) return Boolean;
   function Is_Lit (B : Blinker) return Boolean;
   --  When the current phase began
   function Phase_Start (B : Blinker) return Keel.Time.Time;
   function On_Time (B : Blinker) return Positive_Span;
   function Off_Time (B : Blinker) return Positive_Span;

   --  Stopped and dark
   procedure Stop (B : out Blinker)
     with Post => Valid (B)
                  and then not Is_Running (B)
                  and then not Is_Lit (B);

   --  Lit at Now for Duty percent of Period, both phases at least
   --  a microsecond
   procedure Start
     (B      : out Blinker;
      Period : Blink_Period;
      Duty   : Percent;
      Now    : Keel.Time.Time)
     with Pre  => Now <= Keel.Time.Max_Clock,
          Post => Valid (B)
                  and then Is_Running (B)
                  and then Is_Lit (B)
                  and then Phase_Start (B) = Now
                  and then On_Time (B) + Off_Time (B) = Period;

   procedure Update (B : in out Blinker; Now : Keel.Time.Time)
     with Pre  => Valid (B)
                  and then Now <= Keel.Time.Max_Clock
                  and then Now >= Phase_Start (B),
          Post => Valid (B)
                  and then Is_Running (B) = Is_Running (B'Old)
                  and then Phase_Start (B) <= Now
                  and then Phase_Start (B) >= Phase_Start (B'Old)
                  and then On_Time (B) = On_Time (B'Old)
                  and then Off_Time (B) = Off_Time (B'Old)
                  and then (if not Is_Running (B) then
                              not Is_Lit (B));

private
   type Blinker is record
      Running : Boolean := False;
      Lit     : Boolean := False;
      On      : Positive_Span := 1;
      Off     : Positive_Span := 1;
      Since   : Keel.Time.Time := 0;
   end record;

   function Valid (B : Blinker) return Boolean is
     (B.Since <= Keel.Time.Max_Clock
      and then B.On <= Blink_Period'Last
      and then B.Off <= Blink_Period'Last
      and then (if not B.Running then not B.Lit));

   function Is_Running (B : Blinker) return Boolean is (B.Running);
   function Is_Lit (B : Blinker) return Boolean is (B.Lit);
   function Phase_Start (B : Blinker) return Keel.Time.Time is
     (B.Since);
   function On_Time (B : Blinker) return Positive_Span is (B.On);
   function Off_Time (B : Blinker) return Positive_Span is (B.Off);
end Keel.Device.LED;
