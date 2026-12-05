--  SPDX-License-Identifier: Apache-2.0
with Keel.PIO.Assembler;
with Keel.PIO.Quadrature_Program;

package body Keel.Encoder.RP2350 is
   package PIO renames Keel.PIO.RP2350;
   package Q renames Keel.PIO.Quadrature_Program;
   package Asm is new Keel.PIO.Assembler;
   use type Keel.PIO.Address;
   use type Keel.PIO.RP2350.Pin_Id;

   procedure Open
     (C : in out Counter;
      Stat : out Status;
      Bias : Keel.GPIO.Pull := Keel.GPIO.Pull_Up;
      Clock : Keel.PIO.Divider := (Int => 1, Frac => 0))
   is
      Offset : Keel.PIO.Address;
   begin
      PIO.Claim (C.B, C.M, Stat);
      if Stat /= Ok then
         return;
      end if;
      PIO.Use_Pin (C.B, C.A, Stat, Bias);
      if Stat = Ok then
         PIO.Use_Pin (C.B, C.A + 1, Stat, Bias);
      end if;
      if Stat /= Ok then
         return;
      end if;
      PIO.Load (C.B, Q.Code, Offset, Stat);
      if Stat /= Ok or else Offset /= 0 then
         Stat := Not_Supported;
         return;
      end if;
      PIO.Configure
        (C.B, C.M, Q.Code, 0,
         (Clock => Clock,
          In_Base => C.A,
          In_Shift => PIO.Shift_Left,
          Out_Shift => PIO.Shift_Right,
          FIFO => PIO.Join_RX,
          others => <>));
      --  Y from zero, and the pins' phase now as the last one, so
      --  the first time round counts nothing
      PIO.Execute (C.B, C.M, Asm.Mov (Asm.Y, Asm.Zeros));
      PIO.Execute (C.B, C.M, Asm.Mov (Asm.ISR, Asm.Zeros));
      PIO.Execute (C.B, C.M, Asm.In_From (Asm.Pins, Q.Pin_Count));
      PIO.Execute (C.B, C.M, Asm.Mov (Asm.OSR, Asm.ISR));
      PIO.Execute (C.B, C.M, Asm.Jmp (Q.Update));
      PIO.Start (C.B, C.M);
      C.Open := True;
   end Open;

   procedure Read (C : Counter; Value : out Count; Stat : out Status)
   is
      W : Keel.PIO.Word := 0;
      Got : Boolean;
   begin
      --  At most eight old words (the joined FIFO's depth)
      for I in 1 .. 8 loop
         PIO.Take (C.B, C.M, W, Got);
         exit when not Got;
      end loop;
      --  A fresh one comes within one time round the loop
      for I in 1 .. 1_000 loop
         PIO.Take (C.B, C.M, W, Got);
         if Got then
            --  Y counts down on a forward step
            Value := 0 - Count (W);
            Stat := Ok;
            return;
         end if;
      end loop;
      Value := 0;
      Stat := Timeout;
   end Read;
end Keel.Encoder.RP2350;
