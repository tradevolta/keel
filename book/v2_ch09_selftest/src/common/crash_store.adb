--  SPDX-License-Identifier: Apache-2.0
with Chip_Reset;
with Commands;     use Commands;
with Console_Shell; use Console_Shell;
with Interfaces;   use Interfaces;
with Keel.Crash;   use Keel.Crash;
with Keel.Faults;  use Keel.Faults;
with Keel.FS;      use type Keel.FS.Result;
with Keel.Startup;

package body Crash_Store is

   --  In the HardFault handler: keep the dump, then start again.
   --  Board.Reboot would first wait for the console to drain, and in
   --  a fault handler the UART's interrupt never comes.
   procedure Keep (D : Dump) is
      R : Keel.FS.Result;
   begin
      Log.Save (D, R);
      Chip_Reset.Now;
   end Keep;

   function H (W : Unsigned_32) return String is
     (Hex (Natural (W and 16#7FFF_FFFF#)));

   procedure Show is
      D : Dump;
      Seq : Unsigned_32;
      Valid : Boolean;
   begin
      Put_Line ("crash log: " & Image (Log.Count) & " of "
                & Image (Log.Slots) & " slots used");
      for N in 1 .. Log.Count loop
         Log.Get (N, D, Seq, Valid);
         if not Valid then
            Put_Line ("#" & Image (N) & " damaged");
         else
            Put_Line ("#" & Image (Integer (Seq)) & " pc " & H (D.PC)
                      & " lr " & H (D.LR) & " crumb "
                      & Image (Integer (D.Breadcrumb and 16#FFFF#)));
            for C in Cause loop
               if Present (D.CFSR, D.HFSR, C) then
                  Put_Line ("   " & C'Image & ": " & Meaning (C));
               end if;
            end loop;
         end if;
      end loop;
   end Show;

   procedure Arm (Ok : out Boolean) is
      R : Keel.FS.Result := Keel.FS.Ok;
   begin
      Ok := Log.Geometry_OK and then Crash_Region.Usable;
      if not Ok then
         return;
      end if;
      if Log.Count > 0 then
         Show;
      end if;
      if Log.Count = Log.Slots then
         Log.Clear (R);
      end if;
      Ok := R = Keel.FS.Ok;
      if Ok then
         Keel.Startup.On_Fault := Keep'Access;
      end if;
   end Arm;
end Crash_Store;
