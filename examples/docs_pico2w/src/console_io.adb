--  SPDX-License-Identifier: Apache-2.0
with Keel.GPIO;        use Keel.GPIO;
with Keel.Time;        use type Keel.Time.Time;
with Keel.Time.Bare;

package body Console_IO is
   use Keel.CLI.Words;

   function Uptime_Ms return Natural is
     (Natural (Keel.Time.Bare.Clock / 1_000 mod 1_000_000_000));

   procedure LED_Command (Args : Arguments) is
   begin
      if Count (Args) = 2 and then Word (Args, 2) = "on" then
         Keel.GPIO.RP2350.Set (LED, High);
      elsif Count (Args) = 2 and then Word (Args, 2) = "off" then
         Keel.GPIO.RP2350.Set (LED, Low);
      else
         Shell.Show_Usage ("led");
         return;
      end if;
      Log.Info ("LED " & Word (Args, 2));
   end LED_Command;

   procedure Add_Command (Args : Arguments) is
      A, B     : Number;
      OK1, OK2 : Boolean := False;
   begin
      if Count (Args) = 3 then
         To_Number (Word (Args, 2), A, OK1);
         To_Number (Word (Args, 3), B, OK2);
      end if;
      if OK1 and then OK2 then
         Shell.Put_Line (Long_Long_Integer'Image
                           (Long_Long_Integer (A) + Long_Long_Integer (B)));
      else
         Shell.Show_Usage ("add");
      end if;
   end Add_Command;
end Console_IO;
