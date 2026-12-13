--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.Ssd13xx.Ssd1306
  with SPARK_Mode => Off
is
   subtype Bus_Bytes is Keel.Device.I2c.Byte_Array;
   use type Bus_Bytes;

   procedure Open (S : in out Screen; Stat : out Status) is
   begin
      S.Opened := True;
      Send_Command (S, Init_Sequence, Stat);
      S.Opened := Stat = Ok;
      Clear (S.Frame);
   end Open;

   function Is_Open (S : Screen) return Boolean is (S.Opened);

   procedure Send_Command
     (S : in out Screen; Command : Byte_Array; Stat : out Status)
   is
   begin
      if not S.Opened then
         Stat := Not_Open;
      elsif Command'Length not in 1 .. 254 then
         Stat := Invalid_Config;
      else
         S.Device.Write
           ([Command_Mode] & Bus_Bytes (Command), Stat);
      end if;
   end Send_Command;

   procedure Clear_Screen (S : in out Screen) is
   begin
      Clear (S.Frame);
   end Clear_Screen;

   procedure Draw_Pixel
     (S : in out Screen; X, Y : Coordinate; On : Boolean := True) is
   begin
      Draw_Pixel (S.Frame, X, Y, On);
   end Draw_Pixel;

   procedure Draw_Horizontal_Line
     (S : in out Screen; X, Y : Coordinate; Length : Natural;
      On : Boolean := True) is
   begin
      Draw_Horizontal_Line (S.Frame, X, Y, Length, On);
   end Draw_Horizontal_Line;

   procedure Draw_Vertical_Line
     (S : in out Screen; X, Y : Coordinate; Length : Natural;
      On : Boolean := True) is
   begin
      Draw_Vertical_Line (S.Frame, X, Y, Length, On);
   end Draw_Vertical_Line;

   procedure Draw_String
     (S : in out Screen; X, Y : Coordinate; Text : String;
      On : Boolean := True) is
   begin
      Draw_String (S.Frame, X, Y, Text, On);
   end Draw_String;

   procedure Display (S : in out Screen; Stat : out Status) is
      Data : Bus_Bytes (0 .. Width);
   begin
      Send_Command (S, Window, Stat);
      for P in Page loop
         exit when Stat /= Ok;
         Data (0) := Data_Mode;
         for X in Column loop
            Data (X + 1) := S.Frame (P * Width + X);
         end loop;
         S.Device.Write (Data, Stat);
      end loop;
   end Display;

   function Get_Buffer (S : Screen) return Frame_Buffer is (S.Frame);
end Keel.Device.Ssd13xx.Ssd1306;
