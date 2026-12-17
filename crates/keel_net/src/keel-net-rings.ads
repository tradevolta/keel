--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.Rings (experimental): the byte ring each socket keeps in
--  a buffer its caller owns (decision 3 of the design). The ring is
--  only indices; the buffer is passed to every call, so the code is
--  in SPARK and proved free of run-time errors, with the counts
--  below as contracts.
package Keel.Net.Rings
  with Pure, SPARK_Mode
is
   --  The largest buffer a ring may use; keeps the index sums in range
   Max_Capacity : constant := 2**24;

   type Ring is record
      Head  : Natural := 0;   --  offset of the oldest byte
      Count : Natural := 0;   --  bytes held
   end record;

   function Valid (R : Ring; Capacity : Natural) return Boolean is
     (Capacity in 1 .. Max_Capacity
      and then R.Head < Capacity
      and then R.Count <= Capacity);

   function Space (R : Ring; Capacity : Natural) return Natural is
     (Capacity - R.Count)
     with Pre => Valid (R, Capacity);

   --  Append as much of Data as fits; Taken bytes were appended
   procedure Put
     (R : in out Ring; Buffer : in out Byte_Array; Data : Byte_Array;
      Taken : out Natural)
     with
       Pre  => Valid (R, Buffer'Length),
       Post => Valid (R, Buffer'Length)
         and then Taken = Natural'Min (Data'Length,
                                       Buffer'Length - R.Count'Old)
         and then R.Count = R.Count'Old + Taken
         and then R.Head = R.Head'Old;

   --  Copy the oldest bytes, up to Data'Length, without removing
   --  them; Got bytes were copied to Data'First ..
   procedure Peek
     (R : Ring; Buffer : Byte_Array; Data : out Byte_Array;
      Got : out Natural)
     with
       Pre  => Valid (R, Buffer'Length),
       Post => Got = Natural'Min (Data'Length, R.Count);

   --  Remove the N oldest bytes
   procedure Drop (R : in out Ring; Capacity : Natural; N : Natural)
     with
       Pre  => Valid (R, Capacity) and then N <= R.Count,
       Post => Valid (R, Capacity) and then R.Count = R.Count'Old - N;

   --  Peek, then Drop what was copied
   procedure Get
     (R : in out Ring; Buffer : Byte_Array; Data : out Byte_Array;
      Got : out Natural)
     with
       Pre  => Valid (R, Buffer'Length),
       Post => Valid (R, Buffer'Length)
         and then Got = Natural'Min (Data'Length, R.Count'Old)
         and then R.Count = R.Count'Old - Got;
end Keel.Net.Rings;
