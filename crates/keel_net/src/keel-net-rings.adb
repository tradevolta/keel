--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.Rings
  with SPARK_Mode
is
   procedure Put
     (R : in out Ring; Buffer : in out Byte_Array; Data : Byte_Array;
      Taken : out Natural)
   is
      Cap : constant Natural := Buffer'Length;
      Tail : constant Natural := (R.Head + R.Count) mod Cap;
   begin
      Taken := Natural'Min (Data'Length, Cap - R.Count);
      for I in 0 .. Taken - 1 loop
         pragma Loop_Invariant (Taken <= Data'Length);
         Buffer (Buffer'First + (Tail + I) mod Cap) :=
           Data (Data'First + I);
      end loop;
      R.Count := R.Count + Taken;
   end Put;

   procedure Peek
     (R : Ring; Buffer : Byte_Array; Data : out Byte_Array;
      Got : out Natural)
   is
      Cap : constant Natural := Buffer'Length;
   begin
      Data := [others => 0];
      Got := Natural'Min (Data'Length, R.Count);
      for I in 0 .. Got - 1 loop
         pragma Loop_Invariant (Got <= Data'Length);
         Data (Data'First + I) := Buffer (Buffer'First + (R.Head + I) mod Cap);
      end loop;
   end Peek;

   procedure Drop (R : in out Ring; Capacity : Natural; N : Natural) is
   begin
      R.Head := (R.Head + N) mod Capacity;
      R.Count := R.Count - N;
      if R.Count = 0 then
         R.Head := 0;
      end if;
   end Drop;

   procedure Get
     (R : in out Ring; Buffer : Byte_Array; Data : out Byte_Array;
      Got : out Natural)
   is
   begin
      Peek (R, Buffer, Data, Got);
      Drop (R, Buffer'Length, Got);
   end Get;
end Keel.Net.Rings;
