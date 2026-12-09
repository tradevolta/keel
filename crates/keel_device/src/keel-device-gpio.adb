--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.Gpio
  with SPARK_Mode => Off
is
   use type Keel.GPIO.Level;

   function Is_Open (P : Gpio_Pin) return Boolean is (P.C /= null);

   function Get_Pin_Capabilities
     (C : Controller'Class; Number : Pin_Number)
      return Pin_Capabilities
   is
      Result : Pin_Capabilities;
   begin
      for M in Pin_Mode loop
         Result.Modes (M) := C.Is_Pin_Mode_Supported (Number, M);
      end loop;
      return Result;
   end Get_Pin_Capabilities;

   function Get_Controller_Capabilities
     (C : Controller'Class) return Controller_Capabilities is
   begin
      return (Pin_Count  => C.Pin_Count,
              Interrupts => False,
              Pin_Muxing => False);
   end Get_Controller_Capabilities;

   procedure Open_Pin
     (C       : aliased in out Controller'Class;
      Number  : Pin_Number;
      Mode    : Pin_Mode;
      P       : in out Gpio_Pin;
      Stat    : out Status;
      Initial : Pin_Value := Keel.GPIO.Low;
      Slew    : Keel.GPIO.Slew_Rate := Keel.GPIO.Slow) is
   begin
      if P.C /= null then
         Stat := In_Use;
      elsif Number >= C.Pin_Count then
         Stat := Invalid_Config;
      elsif not C.Is_Pin_Mode_Supported (Number, Mode) then
         Stat := Not_Supported;
      else
         C.Open_Pin (Number, Mode, Initial, Slew, Stat);
         if Stat = Ok then
            P.C := C'Unchecked_Access;
            P.Number := Number;
            P.Mode := Mode;
         end if;
      end if;
   end Open_Pin;

   procedure Close_Pin (P : in out Gpio_Pin; Stat : out Status) is
   begin
      if P.C = null then
         Stat := Not_Open;
      else
         P.C.Close_Pin (P.Number, Stat);
         if Stat = Ok then
            P.C := null;
         end if;
      end if;
   end Close_Pin;

   procedure Read
     (P     : in out Gpio_Pin;
      Value : out Pin_Value;
      Stat  : out Status) is
   begin
      Value := Keel.GPIO.Low;
      if P.C = null then
         Stat := Not_Open;
      else
         P.C.Read (P.Number, Value, Stat);
      end if;
   end Read;

   procedure Write
     (P     : in out Gpio_Pin;
      Value : Pin_Value;
      Stat  : out Status) is
   begin
      if P.C = null then
         Stat := Not_Open;
      elsif not Is_Output (P.Mode) then
         Stat := Not_Supported;
      else
         P.C.Write (P.Number, Value, Stat);
      end if;
   end Write;

   procedure Toggle (P : in out Gpio_Pin; Stat : out Status) is
      Now : Pin_Value;
   begin
      if P.C /= null and then not Is_Output (P.Mode) then
         Stat := Not_Supported;
         return;
      end if;
      Read (P, Now, Stat);
      if Stat = Ok then
         Write
           (P,
            (if Now = Keel.GPIO.High then Keel.GPIO.Low
             else Keel.GPIO.High),
            Stat);
      end if;
   end Toggle;

   function Get_Pin_Number (P : Gpio_Pin) return Pin_Number is
     (P.Number);
   function Get_Pin_Mode (P : Gpio_Pin) return Pin_Mode is (P.Mode);
end Keel.Device.Gpio;
