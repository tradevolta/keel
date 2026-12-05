--  SPDX-License-Identifier: Apache-2.0
package body Model_24LC is
   pragma Warnings (Off, "formal parameter * is not referenced");
   use type Keel.Time.Time;

   Now : Keel.Time.Time := 0;
   Busy_Until : Keel.Time.Time := 0;
   Pointer : Natural := 0;

   function Answers (To : Device_Address) return Boolean is
     (Present and then To = 16#50# and then Now >= Busy_Until);

   procedure Write
     (Bus : in out Controller; To : Device_Address; Data : Byte_Array;
      Stat : out Status)
   is
      Page_Start : Natural;
   begin
      if not Answers (To) then
         Refusals := Refusals + 1;
         Stat := No_Device;
         return;
      end if;
      Pointer := (Natural (Data (Data'First)) * 256
                  + Natural (Data (Data'First + 1))) mod Memory'Length;
      if Data'Length > 2 then
         --  The page latch: past the page's end, back to its start
         Page_Start := Pointer - Pointer mod 32;
         for I in Data'First + 2 .. Data'Last loop
            Memory (Pointer) := Data (I);
            Pointer := Page_Start + (Pointer + 1) mod 32;
         end loop;
         Page_Writes := Page_Writes + 1;
         Busy_Until := Now + Keel.Time.Microseconds (5_000);
      end if;
      Stat := Ok;
   end Write;

   procedure Read
     (Bus : in out Controller; From : Device_Address;
      Data : out Byte_Array; Stat : out Status) is
   begin
      Data := [others => 16#FF#];
      if not Answers (From) then
         Stat := No_Device;
         return;
      end if;
      for B of Data loop
         B := Memory (Pointer);
         Pointer := (Pointer + 1) mod Memory'Length;
      end loop;
      Stat := Ok;
   end Read;

   procedure Write_Read
     (Bus : in out Controller; To : Device_Address;
      Command : Byte_Array; Data : out Byte_Array; Stat : out Status) is
   begin
      Write (Bus, To, Command, Stat);
      if Stat = Ok then
         Read (Bus, To, Data, Stat);
      else
         Data := [others => 16#FF#];
      end if;
   end Write_Read;

   function Clock return Keel.Time.Time is
   begin
      Now := Now + Keel.Time.Microseconds (100);
      return Now;
   end Clock;

   procedure Wait_Until (Deadline : Keel.Time.Time) is
   begin
      if Deadline > Now then
         Now := Deadline;
      end if;
   end Wait_Until;
end Model_24LC;
