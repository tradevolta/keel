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
