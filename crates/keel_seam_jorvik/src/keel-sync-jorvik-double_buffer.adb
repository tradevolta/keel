--  SPDX-License-Identifier: Apache-2.0
package body Keel.Sync.Jorvik.Double_Buffer is
   package Rules renames Keel.Sync.Double_Buffer;

   Data : array (Rules.Slot) of aliased Element;

   protected Exchange with Priority => Ceiling is
      function Back_Slot return Rules.Slot;
      procedure Publish (Swapped : out Boolean);
      procedure Acquire (Slot : out Rules.Slot; Got : out Boolean);
      procedure Release;
      function Get return Rules.State;
   private
      Book : Rules.State;
   end Exchange;

   protected body Exchange is
      function Back_Slot return Rules.Slot is (Rules.Back (Book));

      procedure Publish (Swapped : out Boolean) is
      begin
         if Book.Written >= Rules.Count'Last - 2 then
            --  Start the books again rather than overflow
            Book := (Front => Book.Front, Fresh => False,
                     Reading => Book.Reading, others => 0);
         end if;
         Rules.Publish (Book, Swapped);
      end Publish;

      procedure Acquire (Slot : out Rules.Slot; Got : out Boolean) is
      begin
         Rules.Acquire (Book, Got);
         Slot := Book.Front;
      end Acquire;

      procedure Release is
      begin
         Rules.Release (Book);
      end Release;

      function Get return Rules.State is (Book);
   end Exchange;

   function Claim return Element_Access is
     (Data (Exchange.Back_Slot)'Access);

   procedure Publish (Swapped : out Boolean) is
   begin
      Exchange.Publish (Swapped);
   end Publish;

   procedure Acquire (Item : out Element_Access; Got : out Boolean) is
      Slot : Rules.Slot;
   begin
      Exchange.Acquire (Slot, Got);
      Item := (if Got then Data (Slot)'Access else null);
   end Acquire;

   procedure Release is
   begin
      Exchange.Release;
   end Release;

   function Counts return Rules.State is (Exchange.Get);
end Keel.Sync.Jorvik.Double_Buffer;
