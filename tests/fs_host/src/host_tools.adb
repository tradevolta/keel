--  SPDX-License-Identifier: Apache-2.0
with Ada.Streams;
with Ada.Streams.Stream_IO;
with Ada.Text_IO; use Ada.Text_IO;
with GNAT.OS_Lib; use GNAT.OS_Lib;

package body Host_Tools is
   function Tool (Name : String) return String is
      Found : GNAT.OS_Lib.String_Access := Locate_Exec_On_Path (Name);
   begin
      if Found /= null then
         declare
            R : constant String := Found.all;
         begin
            Free (Found);
            return R;
         end;
      end if;
      if Is_Executable_File ("/usr/sbin/" & Name) then
         return "/usr/sbin/" & Name;
      elsif Is_Executable_File ("/sbin/" & Name) then
         return "/sbin/" & Name;
      end if;
      raise Program_Error with Name & " not found: install dosfstools"
        & " and mtools";
   end Tool;

   function Run (Name, Args, Log : String) return Integer is
      List : String_List_Access := Argument_String_To_List (Args);
      Code : Integer;
      Done : Boolean;
      F : File_Type;
   begin
      Spawn (Tool (Name), List.all, Log, Done, Code);
      if not Done then
         Code := -1;
      end if;
      Free (List);
      Output := Null_Unbounded_String;
      Open (F, In_File, Log);
      while not End_Of_File (F) loop
         Append (Output, Get_Line (F) & ASCII.LF);
      end loop;
      Close (F);
      return Code;
   end Run;

   function Text_Of (File_Path : String) return String is
      use Ada.Streams;
      use Ada.Streams.Stream_IO;
      F : Ada.Streams.Stream_IO.File_Type;
      Last : Stream_Element_Offset;
   begin
      Open (F, In_File, File_Path);
      declare
         Buf : Stream_Element_Array
           (1 .. Stream_Element_Offset (Size (F)));
         R : String (1 .. Buf'Length);
      begin
         Read (F, Buf, Last);
         Close (F);
         for I in R'Range loop
            R (I) := Character'Val (Buf (Stream_Element_Offset (I)));
         end loop;
         return R;
      end;
   end Text_Of;

   procedure Say (Line : String) is
      Width : constant := 72;
      First : Natural := Line'First;
      Indent : Natural := 0;
   begin
      while Line'Last - First + 1 + Indent > Width loop
         declare
            Cut : Natural := First + Width - Indent;
         begin
            while Cut > First and then Line (Cut) /= ' ' loop
               Cut := Cut - 1;
            end loop;
            if Cut = First then
               Cut := First + Width - Indent;
            end if;
            Ada.Text_IO.Put_Line
              ([1 .. Indent => ' '] & Line (First .. Cut - 1));
            First := Cut + (if Line (Cut) = ' ' then 1 else 0);
            Indent := 2;
         end;
      end loop;
      Ada.Text_IO.Put_Line
        ([1 .. Indent => ' '] & Line (First .. Line'Last));
   end Say;
end Host_Tools;
