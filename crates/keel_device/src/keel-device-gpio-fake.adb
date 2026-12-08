--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.Gpio.Fake
  with SPARK_Mode => Off
is
   use type Keel.GPIO.Level;

   --  True, and Stat set, if a failure was queued
   function Take_Failure
     (C : in out Controller; Stat : out Status) return Boolean is
   begin
      if C.Failing then
         C.Failing := False;
         Stat := C.Failure;
         return True;
      end if;
      Stat := Ok;
      return False;
   end Take_Failure;

   procedure Drive (C : in out Controller; N : Pin_Number;
                    To : Pin_Value) is
   begin
      C.Pins (N).Driven := True;
      C.Pins (N).Outside := To;
   end Drive;

   procedure Release (C : in out Controller; N : Pin_Number) is
   begin
      C.Pins (N).Driven := False;
   end Release;

   function Output_Level (C : Controller; N : Pin_Number)
     return Pin_Value is (C.Pins (N).Output);

   function Writes (C : Controller; N : Pin_Number) return Natural is
     (C.Pins (N).Writes);

   procedure Refuse (C : in out Controller; Mode : Pin_Mode) is
   begin
      C.Refused (Mode) := True;
   end Refuse;

   procedure Fail_Next (C : in out Controller; Stat : Status) is
   begin
      C.Failing := True;
      C.Failure := Stat;
   end Fail_Next;

   overriding function Pin_Count (C : Controller) return Natural is
     (Natural (C.Last) + 1);

   overriding function Is_Pin_Mode_Supported
     (C : Controller; Number : Pin_Number; Mode : Pin_Mode)
      return Boolean is
     (Number <= C.Last and then not C.Refused (Mode));

   overriding function Is_Pin_Open
     (C : Controller; Number : Pin_Number) return Boolean is
     (Number <= C.Last and then C.Pins (Number).Open);

   overriding procedure Open_Pin
     (C       : in out Controller;
      Number  : Pin_Number;
      Mode    : Pin_Mode;
      Initial : Pin_Value;
      Slew    : Keel.GPIO.Slew_Rate;
      Stat    : out Status)
   is
      pragma Unreferenced (Slew);
   begin
      if Take_Failure (C, Stat) then
         return;
      elsif Number > C.Last then
         Stat := Invalid_Config;
      elsif C.Refused (Mode) then
         Stat := Not_Supported;
      elsif C.Pins (Number).Open then
         Stat := In_Use;
      else
         C.Pins (Number).Open := True;
         C.Pins (Number).Mode := Mode;
         C.Pins (Number).Output := Initial;
         Stat := Ok;
      end if;
   end Open_Pin;

   overriding procedure Close_Pin
     (C : in out Controller; Number : Pin_Number; Stat : out Status) is
   begin
      if Take_Failure (C, Stat) then
         return;
      elsif Number > C.Last or else not C.Pins (Number).Open then
         Stat := Not_Open;
      else
         C.Pins (Number).Open := False;
         Stat := Ok;
      end if;
   end Close_Pin;

   overriding procedure Read
     (C      : in out Controller;
      Number : Pin_Number;
      Value  : out Pin_Value;
      Stat   : out Status) is
   begin
      Value := Keel.GPIO.Low;
      if Take_Failure (C, Stat) then
         return;
      elsif Number > C.Last or else not C.Pins (Number).Open then
         Stat := Not_Open;
         return;
      end if;
      declare
         P : Pin_State renames C.Pins (Number);
      begin
         case P.Mode is
            when Output =>
               Value := P.Output;
            when Output_Open_Drain =>
               if P.Output = Keel.GPIO.Low then
                  Value := Keel.GPIO.Low;
               elsif P.Driven then
                  Value := P.Outside;
               else
                  Value := Keel.GPIO.High;
               end if;
            when Input | Input_Pull_Up | Input_Pull_Down =>
               if P.Driven then
                  Value := P.Outside;
               elsif P.Mode = Input_Pull_Up then
                  Value := Keel.GPIO.High;
               else
                  Value := Keel.GPIO.Low;
               end if;
         end case;
      end;
   end Read;

   overriding procedure Write
     (C      : in out Controller;
      Number : Pin_Number;
      Value  : Pin_Value;
      Stat   : out Status) is
   begin
      if Take_Failure (C, Stat) then
         return;
      elsif Number > C.Last or else not C.Pins (Number).Open then
         Stat := Not_Open;
      elsif not Is_Output (C.Pins (Number).Mode) then
         Stat := Not_Supported;
      else
         C.Pins (Number).Output := Value;
         C.Pins (Number).Writes := C.Pins (Number).Writes + 1;
         Stat := Ok;
      end if;
   end Write;
end Keel.Device.Gpio.Fake;
