--  SPDX-License-Identifier: Apache-2.0
with Interfaces; use Interfaces;
with Cuts;

package body Sim_Flash is
   procedure Read (Offset : Natural; Data : out Byte_Array) is
   begin
      for I in Data'Range loop
         Data (I) := Mem (Offset + I - Data'First);
      end loop;
   end Read;

   procedure Program (Offset : Natural; Data : Byte_Array;
                      Stat : out Status)
   is
      Units : constant Natural := Data'Length / Program_Unit;
   begin
      pragma Assert (Aligned (Offset) and then Aligned (Data'Length));
      for U in 0 .. Units - 1 loop
         declare
            At_Mem  : constant Natural := Offset + U * Program_Unit;
            At_Data : constant Natural := Data'First + U * Program_Unit;
         begin
            if Budget = 0 then
               --  Some of this unit's bits made it, some not
               for I in 0 .. Program_Unit - 1 loop
                  Mem (At_Mem + I) := Mem (At_Mem + I)
                    and (Data (At_Data + I) or Byte (Cuts.Next and 255));
               end loop;
               raise Cuts.Power_Cut;
            end if;
            if Budget > 0 then
               Budget := Budget - 1;
            end if;
            Spent := Spent + 1;
            for I in 0 .. Program_Unit - 1 loop
               if Mem (At_Mem + I) /= Erased then
                  Overwrites := Overwrites + 1;
                  exit;
               end if;
            end loop;
            for I in 0 .. Program_Unit - 1 loop
               Mem (At_Mem + I) := Mem (At_Mem + I) and Data (At_Data + I);
            end loop;
         end;
      end loop;
      Stat := Ok;
   end Program;

   procedure Erase (S : Natural; Stat : out Status) is
      First : constant Natural := S * Sector_Size;
   begin
      if Budget = 0 then
         --  An erase cut short: some bytes erased, the rest anything;
         --  a third of the time it hadn't begun
         declare
            Done : constant Natural :=
              (if Cuts.Below (3) = 0 then 0 else Cuts.Below (Sector_Size));
         begin
            if Done = 0 then
               raise Cuts.Power_Cut;
            end if;
            for I in 0 .. Sector_Size - 1 loop
               Mem (First + I) :=
                 (if I < Done then Erased else Byte (Cuts.Next and 255));
            end loop;
         end;
         raise Cuts.Power_Cut;
      end if;
      if Budget > 0 then
         Budget := Budget - 1;
      end if;
      Spent := Spent + 1;
      Mem (First .. First + Sector_Size - 1) := [others => Erased];
      Erases (S) := Erases (S) + 1;
      Stat := Ok;
   end Erase;

   procedure Scramble is
   begin
      for B of Mem loop
         B := Byte (Cuts.Next and 255);
      end loop;
   end Scramble;
end Sim_Flash;
