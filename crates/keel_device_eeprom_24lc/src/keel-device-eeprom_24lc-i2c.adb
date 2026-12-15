--  SPDX-License-Identifier: Apache-2.0
with Keel.Drivers.EEPROM_24LC;
with Keel.Device.I2C_Bus.Controller_View;

package body Keel.Device.EEPROM_24LC.I2C
  with SPARK_Mode => Off
is
   use type Keel.Bus.I2C.Status;

   package Driver is new Keel.Drivers.EEPROM_24LC
     (Keel.Device.I2C_Bus.Controller_View.Signature, Timer, Size, Page);

   function Address_Of (M : Memory) return Keel.Bus.I2C.Device_Address is
     (M.Device.Settings_Of.Device_Address);

   procedure Finish
     (M : in out Memory; S : Keel.Bus.I2C.Status; Stat : out Status) is
   begin
      M.Last := S;
      Stat := (if S = Keel.Bus.I2C.Ok then Ok else Io_Error);
   end Finish;

   procedure Open (M : in out Memory; Stat : out Status) is
      B : Byte_Array (0 .. 0);
   begin
      M.Opened := False;
      if not M.Device.Is_Open then
         Stat := Not_Open;
         return;
      end if;
      if not Driver.Geometry_OK then
         Stat := Invalid_Config;
         return;
      end if;
      M.Opened := True;
      Read (M, 0, B, Stat);
      M.Opened := Stat = Ok;
   end Open;

   function Is_Open (M : Memory) return Boolean is (M.Opened);
   function Size_Of (M : Memory) return Positive is (Size);
   function Page_Size_Of (M : Memory) return Positive is (Page);

   procedure Read
     (M : in out Memory; Address : Natural; Data : out Byte_Array;
      Stat : out Status)
   is
      S : Keel.Bus.I2C.Status := Keel.Bus.I2C.Ok;
      First : Natural := Data'First;
      N : Natural;
   begin
      Data := [others => 0];
      if not M.Opened then
         Stat := Not_Open;
         return;
      elsif not In_Range (Size, Address, Data'Length) then
         Stat := Invalid_Config;
         return;
      end if;
      while First <= Data'Last and then S = Keel.Bus.I2C.Ok loop
         N := Natural'Min (Read_Chunk, Data'Last - First + 1);
         Driver.Read
           (M.Device.all, Address + (First - Data'First),
            Data (First .. First + N - 1), S, Address_Of (M));
         First := First + N;
      end loop;
      Finish (M, S, Stat);
   end Read;

   procedure Write
     (M : in out Memory; Address : Natural; Data : Byte_Array;
      Stat : out Status)
   is
      S : Keel.Bus.I2C.Status;
   begin
      if not M.Opened then
         Stat := Not_Open;
         return;
      elsif not In_Range (Size, Address, Data'Length) then
         Stat := Invalid_Config;
         return;
      end if;
      Driver.Write (M.Device.all, Address, Data, S, Address_Of (M));
      Finish (M, S, Stat);
   end Write;

   procedure Read_Byte
     (M : in out Memory; Address : Natural; Value : out Byte;
      Stat : out Status)
   is
      B : Byte_Array (0 .. 0);
   begin
      Read (M, Address, B, Stat);
      Value := B (0);
   end Read_Byte;

   procedure Write_Byte
     (M : in out Memory; Address : Natural; Value : Byte;
      Stat : out Status) is
   begin
      Write (M, Address, [Value], Stat);
   end Write_Byte;

   function Last_Bus_Status (M : Memory) return Keel.Bus.I2C.Status is
     (M.Last);
end Keel.Device.EEPROM_24LC.I2C;
