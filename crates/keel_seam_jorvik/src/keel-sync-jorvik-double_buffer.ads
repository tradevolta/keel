--  SPDX-License-Identifier: Apache-2.0
--  A double buffer between two tasks, as a protected object. The
--  data are two Elements, and what the tasks call is the rules of
--  Keel.Sync.Double_Buffer, one protected action each: the writer
--  claims the back element, fills it where it is, with no copy, and
--  publishes it; the reader acquires the front, uses it, and
--  releases it. Neither ever waits for the other: a sample that
--  can't be taken in is lost and counted.
with Keel.Sync.Double_Buffer;
with System;

generic
   type Element is private;
   Ceiling : System.Any_Priority := System.Priority'Last;
package Keel.Sync.Jorvik.Double_Buffer is
   type Element_Access is access all Element;

   --  Fill what this returns, then call Publish
   function Claim return Element_Access;

   --  Swapped: the sample is now what the reader gets next. Not
   --  Swapped: the reader was using the front, and the sample is lost.
   procedure Publish (Swapped : out Boolean);

   --  Got: Item is the newest sample, not seen before, and the
   --  reader may use it until Release
   procedure Acquire (Item : out Element_Access; Got : out Boolean);
   procedure Release;

   function Counts return Keel.Sync.Double_Buffer.State;
end Keel.Sync.Jorvik.Double_Buffer;
