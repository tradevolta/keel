--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.Gpio.RP2350
  with SPARK_Mode => Off
is
   Last : constant Pin_Number := Pin_Number (Chip.Pin_Id'Last);

   --  The HAL's Status in this layer's terms
   function To_Status (S : Keel.Status) return Status is
     (case S is
        when Keel.Ok            => Ok,
        when Keel.In_Use        => In_Use,
        when Keel.Not_Supported => Not_Supported,
        when Keel.Timeout       => Io_Error);

   overriding function Pin_Count (C : Controller) return Natural is
     (Natural (Last) + 1);

   overriding function Is_Pin_Mode_Supported
     (C : Controller; Number : Pin_Number; Mode : Pin_Mode)
      return Boolean is
     (Number <= Last
      and then Mode /= Output_Open_Drain
      and then (Mode /= Input_Pull_Down
                or else Chip.Supports_Pull_Down));

   overriding function Is_Pin_Open
     (C : Controller; Number : Pin_Number) return Boolean is
     (Number <= Last
      and then C.Slots (Chip.Pin_Id (Number)).Kind /= Closed);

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
      if Number > Last then
         Stat := Invalid_Config;
         return;
      elsif Mode = Output_Open_Drain then
         Stat := Not_Supported;
         return;
      end if;
      declare
         P : Slot renames C.Slots (Chip.Pin_Id (Number));
      begin
         if P.Kind /= Closed then
            Stat := In_Use;
            return;
         end if;
         if not Chip.Is_Enabled then
            Chip.Enable;
         end if;
         if Mode = Output then
            Chip.Claim (P.O, (Initial => Initial, Slew => Slew), S);
            if S = Keel.Ok then
               P.Kind := As_Output;
            end if;
         else
            Chip.Claim (P.I, (Bias => Bias_Of (Mode)), S);
            if S = Keel.Ok then
               P.Kind := As_Input;
            end if;
         end if;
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
         P : Slot renames C.Slots (Chip.Pin_Id (Number));
      begin
         case P.Kind is
            when As_Output => Chip.Release (P.O);
            when As_Input  => Chip.Release (P.I);
            when Closed    => null;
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
         P : Slot renames C.Slots (Chip.Pin_Id (Number));
      begin
         Value := (if P.Kind = As_Output then Chip.Driven (P.O)
                   else Chip.Get (P.I));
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
      elsif C.Slots (Chip.Pin_Id (Number)).Kind /= As_Output then
         Stat := Not_Supported;
      else
         Chip.Set (C.Slots (Chip.Pin_Id (Number)).O, Value);
         Stat := Ok;
      end if;
   end Write;
end Keel.Device.Gpio.RP2350;
