--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.LED.Gpio
  with SPARK_Mode => Off
is
   function Is_Open (D : Gpio_LED) return Boolean is
     (Keel.Device.Gpio.Is_Open (D.Pin));

   --  Light or darken the pin; D.Lit follows only on success
   procedure Show (D : in out Gpio_LED; Lit : Boolean;
                   Stat : out Status) is
   begin
      Keel.Device.Gpio.Write
        (D.Pin, Keel.GPIO.Level_For (Lit, D.Active), Stat);
      if Stat = Ok then
         D.Lit := Lit;
      end if;
   end Show;

   procedure Open
     (D      : in out Gpio_LED;
      C      : aliased in out Keel.Device.Gpio.Controller'Class;
      Number : Pin_Number;
      Stat   : out Status;
      Active : Keel.GPIO.Polarity := Keel.GPIO.Active_High;
      Mode   : Pin_Mode := Output) is
   begin
      if not Is_Output (Mode) then
         Stat := Invalid_Config;
         return;
      end if;
      Keel.Device.Gpio.Open_Pin
        (C, Number, Mode, D.Pin, Stat,
         Initial => Keel.GPIO.Level_For (False, Active));
      if Stat = Ok then
         D.Active := Active;
         D.Lit := False;
         Stop (D.Blinks);
      end if;
   end Open;

   procedure Close (D : in out Gpio_LED; Stat : out Status) is
   begin
      Keel.Device.Gpio.Close_Pin (D.Pin, Stat);
      if Stat = Ok then
         Stop (D.Blinks);
         D.Lit := False;
      end if;
   end Close;

   procedure Set (D : in out Gpio_LED; Lit : Boolean;
                  Stat : out Status) is
   begin
      Show (D, Lit, Stat);
      if Stat = Ok then
         Stop (D.Blinks);
      end if;
   end Set;

   procedure On (D : in out Gpio_LED; Stat : out Status) is
   begin
      Set (D, True, Stat);
   end On;

   procedure Off (D : in out Gpio_LED; Stat : out Status) is
   begin
      Set (D, False, Stat);
   end Off;

   procedure Toggle (D : in out Gpio_LED; Stat : out Status) is
   begin
      Set (D, not D.Lit, Stat);
   end Toggle;

   procedure Blink
     (D      : in out Gpio_LED;
      Period : Blink_Period;
      Duty   : Percent;
      Now    : Keel.Time.Time;
      Stat   : out Status) is
   begin
      Show (D, True, Stat);
      if Stat = Ok then
         Start (D.Blinks, Period, Duty,
                Keel.Time.Time'Min (Now, Keel.Time.Max_Clock));
      end if;
   end Blink;

   procedure Update
     (D    : in out Gpio_LED;
      Now  : Keel.Time.Time;
      Stat : out Status) is
   begin
      Stat := (if Is_Open (D) then Ok else Not_Open);
      if Stat /= Ok or else not Is_Running (D.Blinks) then
         return;
      end if;
      Update
        (D.Blinks,
         Keel.Time.Time'Max
           (Phase_Start (D.Blinks),
            Keel.Time.Time'Min (Now, Keel.Time.Max_Clock)));
      if Is_Lit (D.Blinks) /= D.Lit then
         --  On a failed write D.Lit stays, so the next Update
         --  tries again
         Show (D, Is_Lit (D.Blinks), Stat);
      end if;
   end Update;

   procedure Stop (D : in out Gpio_LED; Stat : out Status) is
   begin
      Set (D, False, Stat);
   end Stop;

   function Is_On (D : Gpio_LED) return Boolean is (D.Lit);
   function Is_Blinking (D : Gpio_LED) return Boolean is
     (Is_Running (D.Blinks));
end Keel.Device.LED.Gpio;
