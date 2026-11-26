--  SPDX-License-Identifier: Apache-2.0
package body Keel.Bus.CAN.Confinement
  with SPARK_Mode
is
   procedure Apply (C : in out Counters; E : Event) is
   begin
      if State (C) = Bus_Off then
         if E = Recovered then
            C := (0, 0);
         end if;
         return;
      end if;
      case E is
         when Sent =>
            if C.TEC > 0 then
               C.TEC := C.TEC - 1;
            end if;
         when Received =>
            if C.REC in 1 .. 127 then
               C.REC := C.REC - 1;
            elsif C.REC > 127 then
               C.REC := After_Passive_Receive;
            end if;
         when Transmit_Error =>
            C.TEC := Natural'Min (C.TEC + 8, Off_Level);
         when Unacknowledged =>
            --  Error active: an active error flag, so plus 8. Error
            --  passive: the passive flag meets no dominant bit, and
            --  exception 1 leaves the count where it is.
            if State (C) = Error_Active then
               C.TEC := C.TEC + 8;
            end if;
         when Receive_Error =>
            C.REC := Natural'Min (C.REC + 1, 255);
         when Dominant_After_Flag =>
            C.REC := Natural'Min (C.REC + 8, 255);
         when Recovered =>
            null;
      end case;
   end Apply;

   procedure Alone (C : in out Counters) is
   begin
      Apply (C, Unacknowledged);
   end Alone;
end Keel.Bus.CAN.Confinement;
