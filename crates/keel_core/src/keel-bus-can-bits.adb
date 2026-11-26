--  SPDX-License-Identifier: Apache-2.0
with Interfaces;

package body Keel.Bus.CAN.Bits
  with SPARK_Mode
is
   function CRC (Bits : Bit_Array) return CRC_15 is
      Reg : CRC_15 := 0;
   begin
      for Next_Bit of Bits loop
         declare
            CRC_Next : constant Boolean := Next_Bit xor (Reg >= 2**14);
         begin
            Reg := Reg * 2;
            if CRC_Next then
               Reg := Reg xor 16#4599#;
            end if;
         end;
      end loop;
      return Reg;
   end CRC;

   --  Put Width bits of Value at B (Last + 1 ..), most significant
   --  first; a 1 is recessive
   procedure Put
     (B     : in out Frame_Bits;
      Last  : in out Natural;
      Value : Natural;
      Width : Positive)
     with Pre  => Width <= 29 and then Last <= Max_Bits - Width,
          Post => Last = Last'Old + Width
   is
      use Interfaces;
      V : constant Unsigned_32 := Unsigned_32 (Value mod 2**30);
   begin
      for I in reverse 0 .. Width - 1 loop
         pragma Loop_Invariant (Last = Last'Loop_Entry + (Width - 1 - I));
         Last := Last + 1;
         B (Last) := (Shift_Right (V, I) and 1) = 1;
      end loop;
   end Put;

   procedure Unstuffed (F : Frame; B : out Frame_Bits; Last : out Natural)
   is
      Bytes : constant Natural := (if F.Remote then 0 else F.Length);
      DLC   : constant Natural := F.Length;
   begin
      B := [others => True];
      Last := 0;
      Put (B, Last, 0, 1);                           --  SOF
      case F.Id.Kind is
         when Standard_Format =>
            Put (B, Last, Natural (F.Id.Base), 11);
            Put (B, Last, (if F.Remote then 1 else 0), 1);   --  RTR
            Put (B, Last, 0, 1);                     --  IDE, dominant
            Put (B, Last, 0, 1);                     --  r0
         when Extended_Format =>
            Put (B, Last, Natural (F.Id.Full / 2**18), 11);
            Put (B, Last, 1, 1);                     --  SRR, recessive
            Put (B, Last, 1, 1);                     --  IDE, recessive
            Put (B, Last, Natural (F.Id.Full mod 2**18), 18);
            Put (B, Last, (if F.Remote then 1 else 0), 1);   --  RTR
            Put (B, Last, 0, 2);                     --  r1, r0
      end case;
      Put (B, Last, DLC, 4);
      for I in 0 .. Bytes - 1 loop
         pragma Loop_Invariant
           (Last = (if F.Id.Kind = Standard_Format then 19 else 39) + 8 * I);
         Put (B, Last, Natural (F.Data (I)), 8);
      end loop;
      Put (B, Last, Natural (CRC (B (1 .. Last))), 15);
   end Unstuffed;

   procedure Stuff
     (Raw : Bit_Array; B : out Frame_Bits; Last : out Natural)
   is
      Run  : Positive := 1;            --  equal bits in a row
      Prev : Boolean  := Raw (1);
   begin
      B := [others => True];
      B (1) := Raw (1);
      Last := 1;
      for I in 2 .. Raw'Last loop
         pragma Loop_Invariant
           (Run in 1 .. 4
            and then Last >= I - 1
            and then 4 * (Last - (I - 1)) + Run <= I - 1);
         if Raw (I) = Prev then
            Run := Run + 1;
         else
            Run := 1;
            Prev := Raw (I);
         end if;
         Last := Last + 1;
         B (Last) := Raw (I);
         if Run = 5 then
            Last := Last + 1;
            B (Last) := not Prev;
            Prev := not Prev;
            Run := 1;
         end if;
      end loop;
   end Stuff;

   procedure Encode
     (F : Frame; Acked : Boolean; B : out Frame_Bits; Last : out Natural)
   is
      Raw  : Frame_Bits;
      N    : Natural;
   begin
      Unstuffed (F, Raw, N);
      Stuff (Raw (1 .. N), B, Last);
      pragma Assert (Last <= 147);
      B (Last + 1) := True;                          --  CRC delimiter
      B (Last + 2) := not Acked;                     --  ACK slot
      B (Last + 3 .. Last + 10) := [others => True]; --  ACK delimiter, EOF
      Last := Last + 10;
   end Encode;
end Keel.Bus.CAN.Bits;
