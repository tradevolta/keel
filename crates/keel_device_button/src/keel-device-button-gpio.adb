--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.Button.GPIO
  with SPARK_Mode => Off
is
   package Base renames Keel.Device.Button.Base;

   function Is_Open (B : GPIO_Button) return Boolean is
     (Keel.Device.GPIO.Is_Open (B.Pin));

   procedure Open
     (B        : in out GPIO_Button;
      C        : aliased in out Keel.Device.GPIO.Controller'Class;
      Number   : Pin_Number;
      Now      : Keel.Time.Time;
      Stat     : out Status;
      Mode     : Pin_Mode := Input_Pull_Up;
      Active   : Keel.GPIO.Polarity := Keel.GPIO.Active_Low;
      Config   : Settings := (others => <>)) is
   begin
      if Is_Output (Mode) then
         Stat := Invalid_Config;
         return;
      end if;
      Keel.Device.GPIO.Open_Pin (C, Number, Mode, B.Pin, Stat);
      if Stat = Ok then
         B.Active := Active;
         B.Config := Config;
         Keel.GPIO.Debounce.Reset
           (B.Filter, Keel.GPIO.Level_For (False, Active));
         Base.Reset (B.Logic, Keel.Time.Time'Min
                                (Now, Keel.Time.Max_Clock));
      end if;
   end Open;

   procedure Close (B : in out GPIO_Button; Stat : out Status) is
   begin
      Keel.Device.GPIO.Close_Pin (B.Pin, Stat);
   end Close;

   procedure Configure (B : in out GPIO_Button; Config : Settings) is
   begin
      B.Config := Config;
   end Configure;

   function Settings_Of (B : GPIO_Button) return Settings is (B.Config);

   procedure Poll
     (B      : in out GPIO_Button;
      Now    : Keel.Time.Time;
      Events : out Event_Set;
      Stat   : out Status)
   is
      Raw     : Keel.GPIO.Level;
      Changed : Boolean;
      --  The clock never runs back or past Max_Clock; hold the
      --  logic's precondition even if a caller's does
      At_Time : constant Keel.Time.Time :=
        Keel.Time.Time'Max
          (Base.Last_Poll (B.Logic),
           Keel.Time.Time'Min (Now, Keel.Time.Max_Clock));
   begin
      Events := No_Events;
      Keel.Device.GPIO.Read (B.Pin, Raw, Stat);
      if Stat /= Ok then
         return;
      end if;
      Keel.GPIO.Debounce.Sample (B.Filter, Raw, Changed);
      Base.Update
        (S       => B.Logic,
         Config  => B.Config,
         Pressed => Keel.GPIO.Is_Active
                      (Keel.GPIO.Debounce.Stable (B.Filter), B.Active),
         Now     => At_Time,
         Events  => Events);
   end Poll;

   function Is_Pressed (B : GPIO_Button) return Boolean is
     (Base.Is_Pressed (B.Logic));
   function Is_Holding (B : GPIO_Button) return Boolean is
     (Base.Is_Holding (B.Logic));
end Keel.Device.Button.GPIO;
