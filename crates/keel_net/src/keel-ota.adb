--  SPDX-License-Identifier: Apache-2.0
package body Keel.OTA
  with SPARK_Mode
is
   procedure Start (C : out Checker; Active : Slot_Id; Running : Version) is
   begin
      C := (Slots => [others => <>], Active => Active, Running => Running);
      C.Slots (Active) :=
        (State => Confirmed, Info => (Ver => Running, others => <>));
   end Start;

   procedure Mark_Written (C : in out Checker; S : Slot_Id; Info : Image_Info)
   is
   begin
      C.Slots (S) := (State => Written, Info => Info);
   end Mark_Written;

   procedure Check_Image
     (C : in out Checker; S : Slot_Id; Signature_Ok : Boolean;
      Allow_Downgrade : Boolean; Stat : out Keel.Net.Net_Status)
   is
   begin
      if C.Slots (S).State /= Written then
         Stat := Keel.Net.Not_Ready;
         return;
      end if;
      if not Signature_Ok or else not C.Slots (S).Info.Signed then
         C.Slots (S).State := Failed;
         Stat := Keel.Net.Security_Error;
         return;
      end if;
      if not Version_Allowed
        (C.Slots (S).Info.Ver, C.Running, Allow_Downgrade)
      then
         C.Slots (S).State := Failed;
         Stat := Keel.Net.Security_Error;
         return;
      end if;
      C.Slots (S).State := Verified;
      Stat := Keel.Net.Ok;
   end Check_Image;

   procedure Confirm
     (C : in out Checker; S : Slot_Id; Stat : out Keel.Net.Net_Status) is
   begin
      if C.Slots (S).State /= Verified then
         Stat := Keel.Net.Not_Ready;
         return;
      end if;
      C.Slots (S).State := Confirmed;
      C.Active := S;
      C.Running := C.Slots (S).Info.Ver;
      Stat := Keel.Net.Ok;
   end Confirm;

   procedure Rollback (C : in out Checker) is
      Other : constant Slot_Id :=
        (if C.Active = Slot_A then Slot_B else Slot_A);
   begin
      if C.Slots (C.Active).State /= Confirmed
        and then C.Slots (Other).State = Confirmed
      then
         C.Slots (C.Active).State := Failed;
         C.Active := Other;
         C.Running := C.Slots (Other).Info.Ver;
      end if;
   end Rollback;
end Keel.OTA;
