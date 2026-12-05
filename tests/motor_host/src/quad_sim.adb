--  SPDX-License-Identifier: Apache-2.0
with Interfaces; use Interfaces;
with Keel.PIO.Quadrature_Program;

package body Quad_Sim is
   package Q renames Keel.PIO.Quadrature_Program;

   function Field (I : Instruction; Low, Bits : Natural) return Natural is
     (Natural (Shift_Right (Unsigned_16 (I), Low)
               and Unsigned_16 (2**Bits - 1)));

   function Source (M : Machine; S : Natural) return Word is
     (case S is
        when 0 => M.Pins,
        when 1 => M.X,
        when 2 => M.Y,
        when 3 => 0,
        when 6 => M.ISR,
        when 7 => M.OSR,
        when others => raise Program_Error with "source" & S'Image);

   --  One instruction; Jumped says it set the PC itself
   procedure Execute
     (M : in out Machine; I : Instruction; Jumped : out Boolean)
   is
      Op : constant Natural := Field (I, 13, 3);
   begin
      Jumped := False;
      case Op is
         when 2#000# =>
            --  JMP: condition in bits 7..5, address in 4..0
            declare
               Cond : constant Natural := Field (I, 5, 3);
               Take : Boolean;
            begin
               case Cond is
                  when 0 => Take := True;
                  when 4 =>
                     Take := M.Y /= 0;
                     M.Y := M.Y - 1;
                  when others =>
                     raise Program_Error with "jmp" & Cond'Image;
               end case;
               if Take then
                  M.PC := Address (Field (I, 0, 5));
                  Jumped := True;
               end if;
            end;
         when 2#010# =>
            --  IN: shift left into the ISR
            declare
               N : constant Natural := Field (I, 0, 5);
               V : constant Word := Source (M, Field (I, 5, 3))
                 and Word (2**N - 1);
            begin
               M.ISR := Word (Shift_Left (Unsigned_32 (M.ISR), N)) or V;
               M.ISR_Count := Natural'Min (32, M.ISR_Count + N);
               if Field (I, 5, 3) = 0 then
                  M.Gap := Natural'Max (M.Gap, M.Now - M.Last_In);
                  M.Last_In := M.Now;
               end if;
            end;
         when 2#011# =>
            --  OUT, shifting right: only OUT ISR here
            declare
               N : constant Natural := Field (I, 0, 5);
               V : constant Word := M.OSR and Word (2**N - 1);
            begin
               if Field (I, 5, 3) /= 6 then
                  raise Program_Error with "out";
               end if;
               M.OSR := Word (Shift_Right (Unsigned_32 (M.OSR), N));
               M.OSR_Count := M.OSR_Count + N;
               M.ISR := V;
               M.ISR_Count := N;
            end;
         when 2#100# =>
            --  PUSH (bit 7 clear); without Block a full FIFO keeps
            --  its words and the ISR is cleared all the same
            if Field (I, 7, 1) /= 0 then
               raise Program_Error with "pull";
            end if;
            if M.Level < M.RX'Length then
               M.RX (M.Level) := M.ISR;
               M.Level := M.Level + 1;
               M.Pushed := M.Pushed + 1;
            elsif Field (I, 5, 1) = 1 then
               raise Program_Error with "blocking push stalls";
            end if;
            M.ISR := 0;
            M.ISR_Count := 0;
         when 2#101# =>
            --  MOV: destination 7..5, operation 4..3, source 2..0
            declare
               V : Word := Source (M, Field (I, 0, 3));
            begin
               case Field (I, 3, 2) is
                  when 0 => null;
                  when 1 => V := not V;
                  when others => raise Program_Error with "bit reverse";
               end case;
               case Field (I, 5, 3) is
                  when 1 => M.X := V;
                  when 2 => M.Y := V;
                  when 5 =>
                     M.PC := Address (V and 31);
                     Jumped := True;
                  when 6 =>
                     M.ISR := V;
                     M.ISR_Count := 0;
                  when 7 =>
                     M.OSR := V;
                     M.OSR_Count := 0;
                  when others => raise Program_Error with "mov";
               end case;
            end;
         when others =>
            raise Program_Error with "opcode" & Op'Image;
      end case;
   end Execute;

   procedure Step (M : in out Machine) is
      Jumped : Boolean;
      Was : constant Address := M.PC;
   begin
      Execute (M, Q.Code.Code (M.PC), Jumped);
      if not Jumped then
         M.PC := (if Was = Q.Code.Wrap then Q.Code.Wrap_Target
                  else Was + 1);
      end if;
      M.Now := M.Now + 1;
   end Step;

   procedure Set_Pins (M : in out Machine; A, B : Boolean) is
   begin
      M.Pins := (if A then 1 else 0) + (if B then 2 else 0);
   end Set_Pins;

   procedure Start (M : out Machine; A, B : Boolean) is
      Jumped : Boolean;
      use Q.Asm;
   begin
      M := (others => <>);
      Set_Pins (M, A, B);
      Execute (M, Mov (Y, Zeros), Jumped);
      Execute (M, Mov (ISR, Zeros), Jumped);
      Execute (M, In_From (Pins, Q.Pin_Count), Jumped);
      Execute (M, Mov (OSR, ISR), Jumped);
      Execute (M, Jmp (Q.Update), Jumped);
      M.Last_In := 0;
      M.Gap := 0;
   end Start;

   procedure Run (M : in out Machine; Cycles : Natural) is
   begin
      for C in 1 .. Cycles loop
         Step (M);
      end loop;
   end Run;

   procedure Read (M : in out Machine; W : out Word; Got : out Boolean)
   is
   begin
      M.Level := 0;
      for C in 1 .. 64 loop
         Step (M);
         exit when M.Level > 0;
      end loop;
      Got := M.Level > 0;
      W := M.RX (0);
      M.Level := 0;
   end Read;

   function Oldest (M : Machine) return Word is (M.RX (0));

   function Y (M : Machine) return Word is (M.Y);
   function Cycle (M : Machine) return Natural is (M.Now);
   function Longest_Gap (M : Machine) return Natural is (M.Gap);
   function Pushes (M : Machine) return Natural is (M.Pushed);
end Quad_Sim;
