--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.Gpio.STM32G4
  with SPARK_Mode => Off
is
   use type Chip.Port_Id;
   use type Chip.Pin_Number;

   Count : constant Natural := Chip.Port_Id'Range_Length * 16;

   function Port_Of (Number : Pin_Number) return Chip.Port_Id is
     (Chip.Port_Id'Val (Number / 16));
   function Pin_Of (Number : Pin_Number) return Chip.Pin_Number is
     (Chip.Pin_Number (Number mod 16));

   function Is_Usable (Number : Pin_Number) return Boolean is
     (Number < Count
      and then
        (case Port_Of (Number) is
           when Chip.A => Pin_Of (Number) not in 13 | 14,
           when Chip.B | Chip.C => True,
           when Chip.D => Pin_Of (Number) = 2,
           when others => False));

   --  The HAL's Status in this layer's terms
   function To_Status (S : Keel.Status) return Status is
     (case S is
        when Keel.Ok            => Ok,
        when Keel.In_Use        => In_Use,
        when Keel.Not_Supported => Not_Supported,
        when Keel.Timeout       => Io_Error);

   overriding function Pin_Count (C : Controller) return Natural is
     (Count);

   overriding function Is_Pin_Mode_Supported
     (C : Controller; Number : Pin_Number; Mode : Pin_Mode)
      return Boolean is (Is_Usable (Number));

   overriding function Is_Pin_Open
     (C : Controller; Number : Pin_Number) return Boolean is
     (Number < Count
      and then C.Slots (Port_Of (Number), Pin_Of (Number)).Kind
                 /= Closed);

   overriding procedure Open_Pin
     (C       : in out Controller;
      Number  : Pin_Number;
      Mode    : Pin_Mode;
      Initial : Pin_Value;
      Slew    : Keel.GPIO.Slew_Rate;
      Stat    : out Status)
   is
      S : Keel.Status;
   begin
      if Number >= Count then
         Stat := Invalid_Config;
         return;
      elsif not Is_Usable (Number) then
         Stat := Not_Supported;
         return;
      end if;
      declare
         P : Slot renames C.Slots (Port_Of (Number), Pin_Of (Number));
         Config : constant Keel.GPIO.Output_Config :=
           (Initial => Initial, Slew => Slew);
      begin
         if P.Kind /= Closed then
            Stat := In_Use;
            return;
         end if;
         case Mode is
            when Output =>
               Chip.Claim (P.O, Config, S);
               if S = Keel.Ok then
                  P.Kind := As_Output;
               end if;
            when Output_Open_Drain =>
               Chip.Claim_Open_Drain (P.O, Config, S);
               if S = Keel.Ok then
                  P.Kind := As_Open_Drain;
               end if;
            when Input | Input_Pull_Up | Input_Pull_Down =>
               Chip.Claim (P.I, (Bias => Bias_Of (Mode)), S);
               if S = Keel.Ok then
                  P.Kind := As_Input;
               end if;
         end case;
         Stat := To_Status (S);
      end;
   end Open_Pin;

   overriding procedure Close_Pin
     (C : in out Controller; Number : Pin_Number; Stat : out Status) is
   begin
      if not C.Is_Pin_Open (Number) then
         Stat := Not_Open;
         return;
      end if;
      declare
         P : Slot renames C.Slots (Port_Of (Number), Pin_Of (Number));
      begin
         case P.Kind is
            when As_Output | As_Open_Drain => Chip.Release (P.O);
            when As_Input                  => Chip.Release (P.I);
            when Closed                    => null;
         end case;
         P.Kind := Closed;
         Stat := Ok;
      end;
   end Close_Pin;

   overriding procedure Read
     (C      : in out Controller;
      Number : Pin_Number;
      Value  : out Pin_Value;
      Stat   : out Status) is
   begin
      Value := Keel.GPIO.Low;
      if not C.Is_Pin_Open (Number) then
         Stat := Not_Open;
         return;
      end if;
      declare
         P : Slot renames C.Slots (Port_Of (Number), Pin_Of (Number));
      begin
         Value :=
           (case P.Kind is
              when As_Output     => Chip.Driven (P.O),
              when As_Open_Drain => Chip.Sense (P.O),
              when As_Input      => Chip.Get (P.I),
              when Closed        => Keel.GPIO.Low);
         Stat := Ok;
      end;
   end Read;

   overriding procedure Write
     (C      : in out Controller;
      Number : Pin_Number;
      Value  : Pin_Value;
      Stat   : out Status) is
   begin
      if not C.Is_Pin_Open (Number) then
         Stat := Not_Open;
         return;
      end if;
      declare
         P : Slot renames C.Slots (Port_Of (Number), Pin_Of (Number));
      begin
         if P.Kind in As_Output | As_Open_Drain then
            Chip.Set (P.O, Value);
            Stat := Ok;
         else
            Stat := Not_Supported;
         end if;
      end;
   end Write;
end Keel.Device.Gpio.STM32G4;
