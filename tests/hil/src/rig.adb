--  SPDX-License-Identifier: Apache-2.0
with Ada.Streams;                 use Ada.Streams;
with GNAT.OS_Lib;
with GNAT.Serial_Communications;  use GNAT.Serial_Communications;
with Sim;

package body Rig is
   Simulated : Boolean := False;
   Ports : array (Board) of Serial_Port;

   --  Bytes read past a line end, kept for the next Receive
   Pending : array (Board) of String (1 .. 4_096);
   Pending_Last : array (Board) of Natural := [others => 0];

   procedure Open (DUT_Port, Tester_Port : String; Simulate : Boolean)
   is
   begin
      Simulated := Simulate;
      if Simulate then
         Sim.Reset;
         return;
      end if;
      --  Both consoles run at 115200 8N1; a read gives up after
      --  100 ms with what it has
      Open (Ports (DUT), Port_Name (DUT_Port));
      Set (Ports (DUT), B115200, Timeout => 0.1);
      Open (Ports (Tester), Port_Name (Tester_Port));
      Set (Ports (Tester), B115200, Timeout => 0.1);
   end Open;

   procedure Close is
   begin
      if not Simulated then
         Close (Ports (DUT));
         Close (Ports (Tester));
      end if;
   end Close;

   procedure Send (To : Board; Line : String) is
      Data : Stream_Element_Array (1 .. Line'Length + 1);
   begin
      if Simulated then
         Sim.Send (To = DUT, Line);
         return;
      end if;
      for I in Line'Range loop
         Data (Stream_Element_Offset (I - Line'First + 1)) :=
           Character'Pos (Line (I));
      end loop;
      Data (Data'Last) := Character'Pos (ASCII.CR);
      Write (Ports (To), Data);
   end Send;

   procedure Receive
     (From : Board; Line : out String; Last : out Natural;
      Got : out Boolean; Timeout_Ms : Positive)
   is
      P : String renames Pending (From);
      N : Natural renames Pending_Last (From);
      Waited : Natural := 0;
      Buf : Stream_Element_Array (1 .. 256);
      Read_Last : Stream_Element_Offset;
   begin
      Last := Line'First - 1;
      Got := False;
      if Simulated then
         Sim.Receive (From = DUT, Line, Last, Got);
         return;
      end if;
      loop
         for I in 1 .. N loop
            if P (I) = ASCII.LF then
               declare
                  E : Natural := I - 1;
               begin
                  if E >= 1 and then P (E) = ASCII.CR then
                     E := E - 1;
                  end if;
                  Last := Line'First - 1
                    + Natural'Min (E, Line'Length);
                  Line (Line'First .. Last) :=
                    P (1 .. Last - Line'First + 1);
                  P (1 .. N - I) := P (I + 1 .. N);
                  N := N - I;
                  Got := True;
                  return;
               end;
            end if;
         end loop;
         exit when Waited >= Timeout_Ms;
         Read (Ports (From), Buf, Read_Last);
         Waited := Waited + 100;
         for K in 1 .. Read_Last loop
            if N < P'Last then
               N := N + 1;
               P (N) := Character'Val (Buf (K));
            end if;
         end loop;
      end loop;
   end Receive;

   function Flash (Crate : String) return Boolean is
      use GNAT.OS_Lib;
      Args : Argument_List_Access :=
        Argument_String_To_List ("swd " & Crate);
      OK : Boolean;
   begin
      if Simulated then
         return Sim.Boot (Crate);
      end if;
      Spawn ("tools/flash", Args.all, OK);
      Free (Args);
      return OK;
   end Flash;
end Rig;
