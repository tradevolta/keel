--  SPDX-License-Identifier: Apache-2.0
--  Keel.OTA (experimental): image checking before a candidate is
--  marked bootable (docs/design/iot-networking.md section 9.3), in
--  SPARK and proved. Signature, version (no downgrade unless
--  allowed) and A/B slot state. The crypto primitive is supplied by
--  the caller (mbedTLS or a secure element); this package decides
--  policy. The bootloader itself is Volume 3 material.
with Keel.Net;

package Keel.OTA
  with Pure, SPARK_Mode
is
   type Version is record
      Major, Minor, Patch : Natural := 0;
   end record;

   type Slot_Id is (Slot_A, Slot_B);
   type Slot_State is
     (Empty, Written, Verified, Confirmed, Failed);

   type Image_Info is record
      Ver    : Version;
      Size   : Natural := 0;
      Signed : Boolean := False;
   end record;

   function Newer (Candidate, Running : Version) return Boolean is
     (Candidate.Major > Running.Major
      or else (Candidate.Major = Running.Major
               and then Candidate.Minor > Running.Minor)
      or else (Candidate.Major = Running.Major
               and then Candidate.Minor = Running.Minor
               and then Candidate.Patch > Running.Patch));

   function Same (A, B : Version) return Boolean is
     (A.Major = B.Major and then A.Minor = B.Minor
      and then A.Patch = B.Patch);

   --  Reject a downgrade unless Allow_Downgrade
   function Version_Allowed
     (Candidate, Running : Version; Allow_Downgrade : Boolean)
      return Boolean is
     (Allow_Downgrade or else Newer (Candidate, Running)
      or else Same (Candidate, Running));

   type Checker is private;

   function Valid (C : Checker) return Boolean;
   function State_Of (C : Checker; S : Slot_Id) return Slot_State;
   function Active_Of (C : Checker) return Slot_Id;
   function Bootable (C : Checker; S : Slot_Id) return Boolean;

   procedure Start (C : out Checker; Active : Slot_Id; Running : Version)
     with Post => Valid (C);

   procedure Mark_Written (C : in out Checker; S : Slot_Id; Info : Image_Info)
     with Pre  => Valid (C),
          Post => Valid (C);

   --  Signature_Ok is the caller's verify result. A bad signature or
   --  a forbidden downgrade marks the slot Failed and not bootable.
   procedure Check_Image
     (C : in out Checker; S : Slot_Id; Signature_Ok : Boolean;
      Allow_Downgrade : Boolean; Stat : out Keel.Net.Net_Status)
     with Pre  => Valid (C),
          Post => Valid (C);

   procedure Confirm
     (C : in out Checker; S : Slot_Id; Stat : out Keel.Net.Net_Status)
     with Pre  => Valid (C),
          Post => Valid (C);

   --  A candidate that fails to confirm rolls back to the other slot
   procedure Rollback (C : in out Checker)
     with Pre  => Valid (C),
          Post => Valid (C);

private
   type Slot_Rec is record
      State : Slot_State := Empty;
      Info  : Image_Info;
   end record;
   type Slot_Array is array (Slot_Id) of Slot_Rec;

   type Checker is record
      Slots   : Slot_Array;
      Active  : Slot_Id := Slot_A;
      Running : Version;
   end record;

   function Valid (C : Checker) return Boolean is (True);
   function State_Of (C : Checker; S : Slot_Id) return Slot_State is
     (C.Slots (S).State);
   function Active_Of (C : Checker) return Slot_Id is (C.Active);
   function Bootable (C : Checker; S : Slot_Id) return Boolean is
     (C.Slots (S).State in Verified | Confirmed);
end Keel.OTA;
