--  SPDX-License-Identifier: Apache-2.0
with Ada.Execution_Time;
with Ada.Real_Time;
with Ada.Task_Identification;
with Keel.Exec.Stack;
with Keel.Time;
with Keel.Time.Jorvik;
with System;
--  The runtime's own record of the running thread: the one place
--  the task's stack bounds are kept
pragma Warnings (Off, "internal GNAT unit");
with System.BB.Threads;
with System.BB.Threads.Queues;
pragma Warnings (On, "internal GNAT unit");
with System.Storage_Elements; use System.Storage_Elements;

package body Task_Stats is
   use type System.Address;
   use type Keel.Time.Time;
   use type Keel.Time.Time_Span;

   --  Paint stops this far below the caller's own frame
   Margin : constant := 256;

   type Slot is record
      Known  : Boolean := False;
      Id     : Ada.Task_Identification.Task_Id;
      Bottom : System.Address := System.Null_Address;
      Size   : Natural := 0;       --  bytes
      Meter  : Keel.Exec.Load.Meter;
   end record;

   type Slot_Array is array (Task_Name) of Slot;

   protected Book with Priority => System.Priority'Last is
      procedure Put (Which : Task_Name; S : Slot);
      procedure Look (Which : Task_Name; R : out Report);
   private
      Slots : Slot_Array;
   end Book;

   function Busy_Of (Id : Ada.Task_Identification.Task_Id)
     return Keel.Exec.Load.Span
   is
      Whole : Ada.Real_Time.Seconds_Count;
      Part  : Ada.Real_Time.Time_Span;
      use type Ada.Real_Time.Time_Span;
   begin
      Ada.Execution_Time.Split (Ada.Execution_Time.Clock (Id), Whole, Part);
      return Keel.Exec.Load.Span
        (Long_Long_Integer (Whole) * 1_000_000
         + Long_Long_Integer (Part / Ada.Real_Time.Microseconds (1)));
   end Busy_Of;

   protected body Book is
      procedure Put (Which : Task_Name; S : Slot) is
      begin
         Slots (Which) := S;
      end Put;

      procedure Look (Which : Task_Name; R : out Report) is
         S : Slot renames Slots (Which);
      begin
         R := (others => <>);
         if not S.Known then
            return;
         end if;
         declare
            Total : constant Keel.Exec.Load.Span := Busy_Of (S.Id);
            Now   : constant Keel.Time.Time := Keel.Time.Jorvik.Clock;
            Words : Keel.Exec.Stack.Words (1 .. S.Size / 4)
              with Import, Address => S.Bottom;
         begin
            if Total >= S.Meter.Last_Busy and then Now > S.Meter.Last_At
              and then Keel.Time.Time_Span (Now - S.Meter.Last_At)
                       in Keel.Exec.Load.Span
            then
               Keel.Exec.Load.Look (S.Meter, Total, Now);
            end if;
            R := (Known      => True,
                  Stack_Size => S.Size,
                  Stack_Used => Keel.Exec.Stack.Used_Bytes (Words),
                  Load       => S.Meter.Current,
                  Peak       => S.Meter.Peak);
         end;
      end Look;
   end Book;

   procedure Register (Which : Task_Name) is
      Thread : constant System.BB.Threads.Thread_Id :=
        System.BB.Threads.Queues.Running_Thread;
      Bottom : constant System.Address := Thread.Bottom_Of_Stack;
      Top    : constant System.Address := Thread.Top_Of_Stack;
      Here   : aliased Integer := 0;
      Free   : constant Integer :=
        Integer (To_Integer (Here'Address) - To_Integer (Bottom)) - Margin;
      Size   : constant Natural :=
        Natural (To_Integer (Top) - To_Integer (Bottom));
      Words  : Keel.Exec.Stack.Words (1 .. Size / 4)
        with Import, Address => Bottom;
      S : Slot;
   begin
      Keel.Exec.Stack.Paint
        (Words, Natural'Min (Natural'Max (Free, 0) / 4, Words'Length));
      S.Known := True;
      S.Id := Ada.Task_Identification.Current_Task;
      S.Bottom := Bottom;
      S.Size := Size;
      Book.Put (Which, S);
   end Register;

   function Get (Which : Task_Name) return Report is
      R : Report;
   begin
      Book.Look (Which, R);
      return R;
   end Get;
end Task_Stats;
