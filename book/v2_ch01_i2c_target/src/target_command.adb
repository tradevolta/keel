--  SPDX-License-Identifier: Apache-2.0
with Board;
with Commands;              use Commands;
with Console_Shell;         use Console_Shell;
with Interfaces;            use type Interfaces.Unsigned_8;
with Keel;                  use type Keel.Status;
with Keel.Bus.I2C;          use Keel.Bus.I2C;
with Keel.Bus.I2C.RP2350;   use Keel.Bus.I2C.RP2350;
with Keel.CLI.Words;        use Keel.CLI.Words;

package body Target_Command is
   Last_Ms : Natural := Natural'Last;
   Opened  : Keel.Status := Keel.Not_Supported;

   function Two (B : Byte) return String is
      H : constant String := Hex (Natural (B));
   begin
      return (if B < 16 then "0" & H (H'Last)
              else H (H'Last - 1 .. H'Last));
   end Two;

   --  target: the traffic count and registers 0x00 to 0x3F
   procedure Show (Args : Arguments) is
   begin
      if Count (Args) /= 1 then
         Show_Usage ("target");
         return;
      end if;
      Put_Line ("target " & Hex (Natural (Own_Address)) & " on GP4/GP5"
                & (if Opened = Keel.Ok then ", " else ", not open, ")
                & Image (Target_Traffic (I2C0)) & " transfers");
      for Row in 0 .. 3 loop
         declare
            Line : String (1 .. 48);
         begin
            for Col in 0 .. 15 loop
               Line (Col * 3 + 1 .. Col * 3 + 3) :=
                 " " & Two (Peek (I2C0, Byte (Row * 16 + Col)));
            end loop;
            Put_Line (Two (Byte (Row * 16)) & ":" & Line);
         end;
      end loop;
   end Show;
   procedure Start is
      Stat : Keel.Status;
   begin
      Console_Shell.Register ("target", "target", Show'Access, Stat);
      pragma Assert (Stat = Keel.Ok);
      --  Open_Target starts the register file at zero, so the fixed
      --  registers are written after it
      Open_Target (I2C0, SDA => 4, SCL => 5, Address => Own_Address,
                   Result => Opened);
      Poke (I2C0, 16#00#, 16#4B#);
      Poke (I2C0, 16#01#, 1);
   end Start;

   procedure Update is
      Now : constant Natural := Board.Uptime_Ms;
   begin
      if Now /= Last_Ms then
         Last_Ms := Now;
         for I in 0 .. 3 loop
            Poke (I2C0, Byte (16#10# + I),
                  Byte ((Now / 2**(8 * I)) mod 256));
         end loop;
      end if;
   end Update;
end Target_Command;
