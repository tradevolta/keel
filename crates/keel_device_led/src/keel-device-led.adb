--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.LED
  with SPARK_Mode
is
   procedure Stop (B : out Blinker) is
   begin
      B := (Running => False, Lit => False, On => 1, Off => 1,
            Since => 0);
   end Stop;

   procedure Start
     (B      : out Blinker;
      Period : Blink_Period;
      Duty   : Percent;
      Now    : Keel.Time.Time)
   is
      On : Keel.Time.Time_Span :=
        Period * Keel.Time.Time_Span (Duty) / 100;
   begin
      if On < 1 then
         On := 1;
      elsif On >= Period then
         On := Period - 1;
      end if;
      B := (Running => True, Lit => True, On => On,
            Off => Period - On, Since => Now);
   end Start;

   procedure Update (B : in out Blinker; Now : Keel.Time.Time) is
      Elapsed : Keel.Time.Time_Span;
      Length  : Positive_Span;
      Next    : Positive_Span;
   begin
      if not B.Running then
         return;
      end if;
      Elapsed := Now - B.Since;
      Length := (if B.Lit then B.On else B.Off);
      Next := (if B.Lit then B.Off else B.On);
      if Elapsed >= Length then
         B.Lit := not B.Lit;
         if Elapsed - Length < Next then
            B.Since := B.Since + Length;
         else
            B.Since := Now;
         end if;
      end if;
   end Update;
end Keel.Device.LED;
