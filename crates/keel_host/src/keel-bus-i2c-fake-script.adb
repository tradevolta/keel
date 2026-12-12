--  SPDX-License-Identifier: Apache-2.0
package body Keel.Bus.I2C.Fake.Script is
   type Step_Kind is (Write_Step, Read_Step, Nack_Step);

   type Step is record
      Kind : Step_Kind := Write_Step;
      Length : Natural := 0;
      Data : Byte_Array (1 .. Max_Bytes) := [others => 0];
   end record;

   Script : array (1 .. Max_Steps) of Step;
   Count : Natural := 0;
   Next : Positive := 1;
   Here : Device_Address := 16#08#;
   Message : String (1 .. 120);
   Message_Length : Natural := 0;

   function Hex (B : Byte) return String is
      H : constant String := "0123456789ABCDEF";
   begin
      return "16#" & H (Natural (B / 16) + 1)
        & H (Natural (B mod 16) + 1) & "#";
   end Hex;

   function Image (N : Natural) return String is
      S : constant String := N'Image;
   begin
      return S (S'First + 1 .. S'Last);
   end Image;

   procedure Fail (Text : String) is
      T : constant String := "step " & Image (Next) & ": " & Text;
      L : constant Natural := Natural'Min (T'Length, Message'Length);
   begin
      if Message_Length = 0 then
         Message (1 .. L) := T (T'First .. T'First + L - 1);
         Message_Length := L;
      end if;
   end Fail;

   procedure Add (S : Step) is
   begin
      if Count = Max_Steps then
         Fail ("script longer than" & Max_Steps'Image & " steps");
      else
         Count := Count + 1;
         Script (Count) := S;
      end if;
   end Add;

   function Expected return String is
     (if Next > Count then "nothing"
      else (case Script (Next).Kind is
              when Write_Step => "a write",
              when Read_Step => "a read",
              when Nack_Step => "a refused address"));

   procedure On_Write
     (Addr : Device_Address; Data : Byte_Array; Ack : out Boolean)
   is
      pragma Unreferenced (Addr);
   begin
      Ack := False;
      if Message_Length > 0 then
         return;
      elsif Next <= Count and then Script (Next).Kind = Nack_Step then
         Next := Next + 1;
         return;
      elsif Next > Count or else Script (Next).Kind /= Write_Step then
         Fail ("a write, expected " & Expected);
         return;
      end if;
      declare
         S : Step renames Script (Next);
      begin
         if Data'Length /= S.Length then
            Fail ("wrote" & Data'Length'Image & " bytes, expected"
                  & S.Length'Image);
            return;
         end if;
         for I in 0 .. S.Length - 1 loop
            if Data (Data'First + I) /= S.Data (I + 1) then
               Fail ("byte" & Natural'(I + 1)'Image & " was "
                     & Hex (Data (Data'First + I)) & ", expected "
                     & Hex (S.Data (I + 1)));
               return;
            end if;
         end loop;
      end;
      Next := Next + 1;
      Ack := True;
   end On_Write;

   procedure On_Read
     (Addr : Device_Address; Data : out Byte_Array; Ack : out Boolean)
   is
      pragma Unreferenced (Addr);
   begin
      Data := [others => 16#FF#];
      Ack := False;
      if Message_Length > 0 then
         return;
      elsif Next <= Count and then Script (Next).Kind = Nack_Step then
         Next := Next + 1;
         return;
      elsif Next > Count or else Script (Next).Kind /= Read_Step then
         Fail ("a read, expected " & Expected);
         return;
      elsif Data'Length /= Script (Next).Length then
         Fail ("read" & Data'Length'Image & " bytes, expected"
               & Script (Next).Length'Image);
         return;
      end if;
      for I in 0 .. Data'Length - 1 loop
         Data (Data'First + I) := Script (Next).Data (I + 1);
      end loop;
      Next := Next + 1;
      Ack := True;
   end On_Read;

   procedure Attach (Addr : Device_Address) is
   begin
      Detach (Here);
      Here := Addr;
      Count := 0;
      Next := 1;
      Message_Length := 0;
      Attach_Model (Addr, On_Write'Access, On_Read'Access);
   end Attach;

   procedure Expect_Write (Data : Byte_Array) is
      S : Step := (Kind => Write_Step, Length => Data'Length,
                   others => <>);
   begin
      S.Data (1 .. Data'Length) := Data;
      Add (S);
   end Expect_Write;

   procedure Expect_Read (Reply : Byte_Array) is
      S : Step := (Kind => Read_Step, Length => Reply'Length,
                   others => <>);
   begin
      S.Data (1 .. Reply'Length) := Reply;
      Add (S);
   end Expect_Read;

   procedure Expect_Nack is
   begin
      Add ((Kind => Nack_Step, others => <>));
   end Expect_Nack;

   function Done return Boolean is
     (Message_Length = 0 and then Next = Count + 1);
   function Taken return Natural is (Next - 1);
   function Steps return Natural is (Count);
   function Problem return String is
     (if Message_Length > 0 then Message (1 .. Message_Length)
      elsif Next <= Count then
        "stopped before step " & Image (Next) & ", " & Expected
      else "");
end Keel.Bus.I2C.Fake.Script;
