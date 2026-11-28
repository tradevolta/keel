--  SPDX-License-Identifier: Apache-2.0
package body Sim_Audio is

   procedure Run
     (P       : Program;
      Words   : Word_Array;
      Log     : out Trace;
      Stalled : out Boolean;
      Forced  : Boolean := False;
      First   : Instruction := 0)
   is
      PC     : Address := 0;
      X      : Word := 0;
      OSR    : Word := 0;
      Left   : Natural := 0;      --  bits still in the OSR
      Next   : Positive := Words'First;
      Side   : Natural := 0;
      Data   : Boolean := False;
      I      : Instruction := (if Forced then First else P.Code (0));
      Once   : Boolean := Forced;
      Side_Bits : constant Natural := P.Side_Bits;
   begin
      Stalled := False;
      for Cycle in Log'Range loop
         declare
            Op     : constant Natural := Natural (I / 2**13);
            Field  : constant Natural := Natural (I / 2**8 mod 32);
            Arg    : constant Natural := Natural (I mod 256);
            Jumped : Boolean := False;
            Sample : Boolean := False;
         begin
            if Field mod 2**(5 - Side_Bits) /= 0 then
               raise Program_Error with "a delay";
            end if;
            Side := Field / 2**(5 - Side_Bits);
            case Op is
               when 0 =>  --  JMP
                  declare
                     Take : Boolean;
                  begin
                     case Arg / 32 is
                        when 0 => Take := True;
                        when 2 =>
                           Take := X /= 0;
                           X := X - 1;
                        when others => raise Program_Error;
                     end case;
                     if Take then
                        PC := Address (Arg mod 32);
                        Jumped := True;
                     end if;
                  end;
               when 3 =>  --  OUT PINS, 1, autopull at 32
                  if Arg /= 16#01# then
                     raise Program_Error with "not OUT PINS, 1";
                  end if;
                  if Left = 0 then
                     if Next > Words'Last then
                        Stalled := True;
                        for C in Cycle .. Log'Last loop
                           Log (C) := (if C = Log'First then (others => <>)
                                       else Log (C - 1));
                        end loop;
                        return;
                     end if;
                     OSR := Words (Next);
                     Next := Next + 1;
                     Left := 32;
                  end if;
                  Data := OSR / 2**31 = 1;
                  OSR := OSR * 2;
                  Left := Left - 1;
               when 2 =>  --  IN PINS, 1
                  if Arg /= 16#01# then
                     raise Program_Error with "not IN PINS, 1";
                  end if;
                  Sample := True;
               when 7 =>  --  SET X
                  if Arg / 32 /= 1 then
                     raise Program_Error with "not SET X";
                  end if;
                  X := Word (Arg mod 32);
               when 5 =>  --  MOV Y, Y: a NOP
                  if Arg /= 16#42# then
                     raise Program_Error with "not MOV Y, Y";
                  end if;
               when others =>
                  raise Program_Error;
            end case;
            Log (Cycle) := (Side => Side, Data => Data, Samples => Sample);
            if Once then
               Once := False;
               if not Jumped then
                  raise Program_Error with "the first must be a JMP";
               end if;
            elsif not Jumped then
               PC := (if PC = P.Wrap then P.Wrap_Target else PC + 1);
            end if;
            I := P.Code (PC);
         end;
      end loop;
   end Run;
end Sim_Audio;
