--  SPDX-License-Identifier: Apache-2.0
with Ada.Streams.Stream_IO; use Ada.Streams.Stream_IO;
with Ada.Unchecked_Deallocation;
with Cuts;

package body Image_Disk is
   use Ada.Streams;

   procedure Free is new Ada.Unchecked_Deallocation (Image, Image_Access);

   procedure Load (D : in out Device; Path : String) is
      F    : File_Type;
      Last : Stream_Element_Offset;
   begin
      Open (F, In_File, Path);
      if D.Data /= null
        and then D.Data'Length /= Stream_Element_Offset (Size (F))
      then
         Free (D.Data);
      end if;
      if D.Data = null then
         D.Data := new Image (0 .. Stream_Element_Offset (Size (F)) - 1);
      end if;
      Read (F, D.Data.all, Last);
      Close (F);
   end Load;

   procedure Save (D : Device; Path : String) is
      F : File_Type;
   begin
      Create (F, Out_File, Path);
      Write (F, D.Data.all);
      Close (F);
   end Save;

   procedure Read
     (D : in out Device; N : Block_Number; Data : out Block;
      Stat : out Status)
   is
      First : constant Stream_Element_Offset :=
        Stream_Element_Offset (N) * Block_Size;
   begin
      if First + Block_Size > D.Data'Length then
         Data := [others => 0];
         Stat := Not_Supported;
         return;
      end if;
      for I in Data'Range loop
         Data (I) := Byte (D.Data (First + Stream_Element_Offset (I)));
      end loop;
      Stat := Ok;
   end Read;

   procedure Write
     (D : in out Device; N : Block_Number; Data : Block;
      Stat : out Status)
   is
      First : constant Stream_Element_Offset :=
        Stream_Element_Offset (N) * Block_Size;
   begin
      if First + Block_Size > D.Data'Length then
         Stat := Not_Supported;
         return;
      end if;
      if D.Budget = 0 then
         raise Cuts.Power_Cut;
      elsif D.Budget > 0 then
         D.Budget := D.Budget - 1;
      end if;
      for I in Data'Range loop
         D.Data (First + Stream_Element_Offset (I)) :=
           Stream_Element (Data (I));
      end loop;
      D.Writes := D.Writes + 1;
      Stat := Ok;
   end Write;

   function Blocks (D : Device) return Block_Number is
     (Block_Number (D.Data'Length / Block_Size));
end Image_Disk;
