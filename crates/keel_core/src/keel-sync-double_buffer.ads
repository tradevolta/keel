--  SPDX-License-Identifier: Apache-2.0
--  Keel.Sync.Double_Buffer: the rules of a double buffer between a
--  writer and a reader, with no hardware and no tasks. Two slots
--  hold the data. The writer fills the back slot, then publishes it
--  and it becomes the front. The reader takes the front, uses it,
--  and releases it. The slot a party uses is never the other's: the
--  back slot is always the other one than the front, and a front
--  that is being read doesn't change. A backend makes each call
--  one protected action; these rules are what GNATprove checks.
package Keel.Sync.Double_Buffer
  with Pure, SPARK_Mode
is
   type Slot is range 0 .. 1;

   --  Counts stop short of Count'Last, which nothing reaches
   subtype Count is Long_Long_Integer range 0 .. 2**60;

   type State is record
      --  The slot the reader takes
      Front     : Slot := 0;
      --  Front holds a sample the reader hasn't taken yet
      Fresh     : Boolean := False;
      --  The reader is using Front
      Reading   : Boolean := False;
      --  Samples published, taken, and lost
      Written   : Count := 0;
      Taken     : Count := 0;
      Lost      : Count := 0;
   end record;

   function Back (S : State) return Slot is (1 - S.Front);

   --  What always holds. Every sample published was taken, or lost,
   --  or is the one waiting; and a sample being read is not waiting.
   function Consistent (S : State) return Boolean is
     (S.Written = S.Taken + S.Lost + (if S.Fresh then 1 else 0)
      and then (if S.Reading then not S.Fresh));

   --  The writer has filled Back (S) and offers it. If the reader is
   --  in the front slot, the sample can't take its place and is
   --  lost. Otherwise it becomes the front; a front the reader never
   --  took is lost.
   procedure Publish (S : in out State; Swapped : out Boolean)
     with Pre  => Consistent (S) and then S.Written < Count'Last - 1,
          Post => Consistent (S)
                  and then S.Written = S.Written'Old + 1
                  and then Swapped = not S.Reading'Old
                  and then S.Reading = S.Reading'Old
                  and then (if Swapped then S.Fresh
                                and then S.Front = Back (S'Old)
                            else S.Front = S.Front'Old
                                 and then S.Fresh = S.Fresh'Old);

   --  The reader asks for the newest sample. Got: it is Front (S),
   --  and the reader holds it until Release.
   procedure Acquire (S : in out State; Got : out Boolean)
     with Pre  => Consistent (S) and then not S.Reading,
          Post => Consistent (S)
                  and then Got = S.Fresh'Old
                  and then S.Reading = Got
                  and then not S.Fresh
                  and then S.Front = S.Front'Old
                  and then S.Taken
                           = S.Taken'Old + (if Got then 1 else 0)
                  and then S.Written = S.Written'Old;

   --  The reader is done with the front
   procedure Release (S : in out State)
     with Pre  => Consistent (S) and then S.Reading,
          Post => Consistent (S)
                  and then not S.Reading
                  and then S.Front = S.Front'Old
                  and then S.Fresh = S.Fresh'Old;
end Keel.Sync.Double_Buffer;
