--  SPDX-License-Identifier: Apache-2.0
--  Keel.LED is a stateful output behavior over a digital line. It knows
--  about polarity and blink timing, but not about a particular GPIO,
--  expander, PWM channel, or board. The line is passed explicitly on
--  every call; the board owns it and the LED never retains a hidden
--  reference. That keeps lifetime rules visible and avoids access-type
--  accessibility traps on embedded targets.
with Keel.GPIO;
with Keel.IO;
with Keel.Time;

package Keel.LED
  with SPARK_Mode => Off
is
   type Configuration is record
      Polarity : Keel.GPIO.Polarity := Keel.GPIO.Active_High;
   end record;

   Default_Configuration : constant Configuration := (others => <>);

   type Blink_State is (Stopped, On_Phase, Off_Phase);

   type LED is limited private;

   procedure Initialize
     (D      : out LED;
      L      : in out Keel.IO.Line;
      Config : Configuration := Default_Configuration;
      Stat   : out Keel.Status);

   procedure On
     (D    : in out LED;
      L    : in out Keel.IO.Line;
      Stat : out Keel.Status);

   procedure Off
     (D    : in out LED;
      L    : in out Keel.IO.Line;
      Stat : out Keel.Status);

   procedure Set
     (D      : in out LED;
      L      : in out Keel.IO.Line;
      Active : Boolean;
      Stat   : out Keel.Status);

   procedure Toggle
     (D    : in out LED;
      L    : in out Keel.IO.Line;
      Stat : out Keel.Status);

   --  Start a blink at Now. Duty is the on-time percentage (1 .. 99).
   --  The first phase is on. Update must be called at least once per
   --  phase for smooth blinking; a late call advances one phase.
   procedure Blink
     (D      : in out LED;
      L      : in out Keel.IO.Line;
      Period : Keel.Time.Duration;
      Duty   : Natural;
      Now    : Keel.Time.Time;
      Stat   : out Keel.Status);

   procedure Update
     (D    : in out LED;
      L    : in out Keel.IO.Line;
      Now  : Keel.Time.Time;
      Stat : out Keel.Status);

   procedure Stop
     (D    : in out LED;
      L    : in out Keel.IO.Line;
      Stat : out Keel.Status);

   function Is_On (D : LED) return Boolean;
   function State_Of (D : LED) return Blink_State;

private
   type LED is limited record
      Config      : Configuration := Default_Configuration;
      Active      : Boolean := False;
      Blink       : Blink_State := Stopped;
      Period      : Keel.Time.Time_Span := Keel.Time.Milliseconds (1_000);
      On_Time     : Keel.Time.Time_Span := Keel.Time.Milliseconds (500);
      Off_Time    : Keel.Time.Time_Span := Keel.Time.Milliseconds (500);
      Phase_Start : Keel.Time.Time := Keel.Time.Time'First;
   end record;
end Keel.LED;
