--  SPDX-License-Identifier: Apache-2.0
with Keel.Bus.I2C.Registers;
with Interfaces; use type Interfaces.Unsigned_8;

package body Keel.Device.Gpio.MCP23017
  with SPARK_Mode => Off
is
   package Registers is new Keel.Bus.I2C.Registers (Bus);

   subtype Device_Status is Keel.Device.Status;
   subtype Pin_Mode is Keel.Device.Pin_Mode;
   subtype Pin_Number is Keel.Device.Pin_Number;
   subtype Pin_Value is Keel.Device.Pin_Value;
   use type Keel.GPIO.Level;

   --  Register numbers (MCP23017 datasheet, 3.2)
   IODIR_A : constant Byte := 16#00#;
   IODIR_B : constant Byte := 16#01#;
   GPPU_A  : constant Byte := 16#0C#;
   GPPU_B  : constant Byte := 16#0D#;
   GPIO_A  : constant Byte := 16#12#;
   GPIO_B  : constant Byte := 16#13#;
   OLAT_A  : constant Byte := 16#14#;
   OLAT_B  : constant Byte := 16#15#;

   function IODIR_Address (P : Port_Index) return Byte is
     (if P = A then IODIR_A else IODIR_B);

   function GPPU_Address (P : Port_Index) return Byte is
     (if P = A then GPPU_A else GPPU_B);

   function GPIO_Address (P : Port_Index) return Byte is
     (if P = A then GPIO_A else GPIO_B);

   function OLAT_Address (P : Port_Index) return Byte is
     (if P = A then OLAT_A else OLAT_B);

   function Port_Of (P : Pin_Index) return Port_Index is
     (if P <= 7 then A else B);

   function Bit_Of (P : Pin_Index) return Natural is
     (Natural (P) mod 8);

   function Mask (B : Natural) return Byte is (Byte (2 ** B));

   function Has (V : Byte; B : Natural) return Boolean is
     ((V and Mask (B)) /= 0);

   function Set_Bit (V : Byte; B : Natural; On : Boolean) return Byte is
     (if On then V or Mask (B) else V and not Mask (B));

   function To_Status (S : Keel.Bus.I2C.Status) return Device_Status is
     (case S is
        when Keel.Bus.I2C.Ok => Keel.Device.Ok,
        when others  => Keel.Device.Io_Error);

   procedure Read_Byte
     (C     : in out Controller;
      Reg   : Byte;
      Value : out Byte;
      Stat  : out Device_Status)
   is
      S : Keel.Bus.I2C.Status;
   begin
      Registers.Read_8 (C.Port.all, C.Address, Reg, Value, S);
      C.Last_Bus := S;
      if S /= Keel.Bus.I2C.Ok then
         --  A failed read may mean the device was reset or another
         --  master changed it, so the shadows can no longer be trusted
         C.Shadow_Valid := False;
      end if;
      Stat := To_Status (S);
   end Read_Byte;

   procedure Write_Byte
     (C    : in out Controller;
      Reg  : Byte;
      Data : Byte;
      Stat : out Device_Status)
   is
      S : Keel.Bus.I2C.Status;
   begin
      Registers.Write_8 (C.Port.all, C.Address, Reg, Data, S);
      C.Last_Bus := S;
      if S /= Keel.Bus.I2C.Ok then
         C.Shadow_Valid := False;
      end if;
      Stat := To_Status (S);
   end Write_Byte;

   --  Read the three shadow registers for both ports. On a failure
   --  the shadow stays invalid, so the next call tries again.
   function Sync (C : in out Controller) return Boolean is
      D, U, O : Byte;
      S       : Keel.Bus.I2C.Status;
   begin
      for P in Port_Index loop
         Registers.Read_8 (C.Port.all, C.Address, IODIR_Address (P), D, S);
         if S /= Keel.Bus.I2C.Ok then
            C.Last_Bus := S;
            C.Shadow_Valid := False;
            return False;
         end if;
         Registers.Read_8 (C.Port.all, C.Address, GPPU_Address (P), U, S);
         if S /= Keel.Bus.I2C.Ok then
            C.Last_Bus := S;
            C.Shadow_Valid := False;
            return False;
         end if;
         Registers.Read_8 (C.Port.all, C.Address, OLAT_Address (P), O, S);
         if S /= Keel.Bus.I2C.Ok then
            C.Last_Bus := S;
            C.Shadow_Valid := False;
            return False;
         end if;
         C.Directions (P) := D;
         C.Pull_Ups (P) := U;
         C.Output_Latches (P) := O;
      end loop;
      C.Shadow_Valid := True;
      return True;
   end Sync;

   function Ensure_Shadow (C : in out Controller) return Boolean is
     (C.Shadow_Valid or else Sync (C));

   overriding function Pin_Count (C : Controller) return Natural is (16);

   overriding function Is_Pin_Mode_Supported
     (C      : Controller;
      Number : Pin_Number;
      Mode   : Pin_Mode) return Boolean is
     (Number <= 15
      and then Mode in Keel.Device.Input
                       | Keel.Device.Input_Pull_Up
                       | Keel.Device.Output);

   overriding function Is_Pin_Open
     (C : Controller; Number : Pin_Number) return Boolean is
     (Number <= 15 and then C.Open (Pin_Index (Number)));

   overriding procedure Open_Pin
     (C       : in out Controller;
      Number  : Pin_Number;
      Mode    : Pin_Mode;
      Initial : Pin_Value;
      Slew    : Keel.GPIO.Slew_Rate;
      Stat    : out Device_Status)
   is
      pragma Unreferenced (Slew);
      P    : Pin_Index;
      Port : Port_Index;
      B    : Natural;
      D, U, O : Byte;
   begin
      if Number > 15 then
         Stat := Keel.Device.Invalid_Config;
         return;
      end if;
      P := Pin_Index (Number);
      if C.Open (P) then
         Stat := Keel.Device.In_Use;
         return;
      end if;
      if not Is_Pin_Mode_Supported (C, Number, Mode) then
         Stat := Keel.Device.Not_Supported;
         return;
      end if;
      Port := Port_Of (P);
      B := Bit_Of (P);
      if not Ensure_Shadow (C) then
         Stat := Keel.Device.Io_Error;
         return;
      end if;

      if Mode = Keel.Device.Output then
         --  Latch first, then direction: the pin never drives
         --  anything but Initial.
         O := Set_Bit (C.Output_Latches (Port), B,
                       Initial = Keel.GPIO.High);
         Write_Byte (C, OLAT_Address (Port), O, Stat);
         if Stat /= Keel.Device.Ok then
            C.Shadow_Valid := False;
            return;
         end if;
         C.Output_Latches (Port) := O;

         D := Set_Bit (C.Directions (Port), B, False);
         Write_Byte (C, IODIR_Address (Port), D, Stat);
         if Stat /= Keel.Device.Ok then
            C.Shadow_Valid := False;
            return;
         end if;
         C.Directions (Port) := D;

         --  No GPPU write here: the chip disconnects a pin's pull-up
         --  while the pin is an output, so it would be one more
         --  transfer that could fail after the pin already drives.
         --  IODIR is the last device write of an output open, so a
         --  successful open always records the pin as open below.
         C.Outputs (P) := True;
      else
         D := Set_Bit (C.Directions (Port), B, True);
         Write_Byte (C, IODIR_Address (Port), D, Stat);
         if Stat /= Keel.Device.Ok then
            C.Shadow_Valid := False;
            return;
         end if;
         C.Directions (Port) := D;

         U := Set_Bit (C.Pull_Ups (Port), B,
                       Mode = Keel.Device.Input_Pull_Up);
         Write_Byte (C, GPPU_Address (Port), U, Stat);
         if Stat /= Keel.Device.Ok then
            C.Shadow_Valid := False;
            return;
         end if;
         C.Pull_Ups (Port) := U;
         C.Outputs (P) := False;
      end if;

      C.Open (P) := True;
      Stat := Keel.Device.Ok;
   end Open_Pin;

   overriding procedure Close_Pin
     (C      : in out Controller;
      Number : Pin_Number;
      Stat   : out Device_Status)
   is
      P    : Pin_Index;
      Port : Port_Index;
      B    : Natural;
      D, U : Byte;
   begin
      if Number > 15 then
         Stat := Keel.Device.Not_Open;
         return;
      end if;
      P := Pin_Index (Number);
      if not C.Open (P) then
         Stat := Keel.Device.Not_Open;
         return;
      end if;
      Port := Port_Of (P);
      B := Bit_Of (P);
      if not Ensure_Shadow (C) then
         Stat := Keel.Device.Io_Error;
         return;
      end if;

      D := Set_Bit (C.Directions (Port), B, True);
      Write_Byte (C, IODIR_Address (Port), D, Stat);
      if Stat /= Keel.Device.Ok then
         C.Shadow_Valid := False;
         return;
      end if;
      C.Directions (Port) := D;

      U := Set_Bit (C.Pull_Ups (Port), B, False);
      Write_Byte (C, GPPU_Address (Port), U, Stat);
      if Stat /= Keel.Device.Ok then
         C.Shadow_Valid := False;
         return;
      end if;
      C.Pull_Ups (Port) := U;

      C.Open (P) := False;
      C.Outputs (P) := False;
      Stat := Keel.Device.Ok;
   end Close_Pin;

   overriding procedure Read
     (C      : in out Controller;
      Number : Pin_Number;
      Value  : out Pin_Value;
      Stat   : out Device_Status)
   is
      P    : Pin_Index;
      Port : Port_Index;
      B    : Natural;
      V    : Byte;
   begin
      Value := Keel.GPIO.Low;
      if Number > 15 then
         Stat := Keel.Device.Not_Open;
         return;
      end if;
      P := Pin_Index (Number);
      if not C.Open (P) then
         Stat := Keel.Device.Not_Open;
         return;
      end if;
      Port := Port_Of (P);
      B := Bit_Of (P);
      if C.Outputs (P) then
         if not Ensure_Shadow (C) then
            Stat := Keel.Device.Io_Error;
            return;
         end if;
         Value := (if Has (C.Output_Latches (Port), B)
                   then Keel.GPIO.High else Keel.GPIO.Low);
         Stat := Keel.Device.Ok;
      else
         Read_Byte (C, GPIO_Address (Port), V, Stat);
         if Stat = Keel.Device.Ok then
            Value := (if Has (V, B)
                      then Keel.GPIO.High else Keel.GPIO.Low);
         end if;
      end if;
   end Read;

   overriding procedure Write
     (C      : in out Controller;
      Number : Pin_Number;
      Value  : Pin_Value;
      Stat   : out Device_Status)
   is
      P    : Pin_Index;
      Port : Port_Index;
      B    : Natural;
      O    : Byte;
   begin
      if Number > 15 then
         Stat := Keel.Device.Not_Open;
         return;
      end if;
      P := Pin_Index (Number);
      if not C.Open (P) then
         Stat := Keel.Device.Not_Open;
         return;
      end if;
      if not C.Outputs (P) then
         Stat := Keel.Device.Not_Supported;
         return;
      end if;
      Port := Port_Of (P);
      B := Bit_Of (P);
      if not Ensure_Shadow (C) then
         Stat := Keel.Device.Io_Error;
         return;
      end if;
      O := Set_Bit (C.Output_Latches (Port), B, Value = Keel.GPIO.High);
      Write_Byte (C, OLAT_Address (Port), O, Stat);
      if Stat = Keel.Device.Ok then
         C.Output_Latches (Port) := O;
      else
         C.Shadow_Valid := False;
      end if;
   end Write;

   function Last_Bus_Status (C : Controller)
     return Keel.Bus.I2C.Status is (C.Last_Bus);
end Keel.Device.Gpio.MCP23017;
