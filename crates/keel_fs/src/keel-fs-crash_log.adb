--  SPDX-License-Identifier: Apache-2.0
package body Keel.FS.Crash_Log
  with SPARK_Mode
is
   Per_Sector : constant Positive :=
     Flash.Sector_Size / Crash.Slot_Size;

   function Slots return Slot_Count is (Flash.Sectors * Per_Sector);

   procedure Read_Slot (I : Natural; S : out Crash.Slot)
     with Pre => Geometry_OK and then I < Slots,
          Always_Terminates
   is
   begin
      Flash.Read (I * Crash.Slot_Size, S);
   end Read_Slot;

   function Count return Slot_Count is
      S : Crash.Slot;
   begin
      for I in 0 .. Slots - 1 loop
         Read_Slot (I, S);
         if Crash.Is_Erased (S) then
            return I;
         end if;
      end loop;
      return Slots;
   end Count;

   procedure Get
     (N : Positive; D : out Keel.Crash.Dump;
      Sequence : out Unsigned_32; Valid : out Boolean)
   is
      S : Crash.Slot;
   begin
      Read_Slot (N - 1, S);
      Crash.Decode (S, D, Sequence, Valid);
   end Get;

   procedure Save (D : Keel.Crash.Dump; R : out Result) is
      N : constant Slot_Count := Count;
      Stat : Status;
   begin
      if N = Slots then
         R := Full;
         return;
      end if;
      Flash.Program
        (N * Crash.Slot_Size, Crash.Encode (D, Unsigned_32 (N) + 1),
         Stat);
      R := (if Stat = Keel.Ok then Ok else Device_Error);
   end Save;

   procedure Clear (R : out Result) is
      Stat : Status;
   begin
      R := Ok;
      for S in 0 .. Flash.Sectors - 1 loop
         Flash.Erase (S, Stat);
         if Stat /= Keel.Ok then
            R := Device_Error;
         end if;
      end loop;
   end Clear;
end Keel.FS.Crash_Log;
