--  SPDX-License-Identifier: Apache-2.0
with Interfaces; use Interfaces;

package body CAN_Models is
   use type Keel.Time.Time;
   package Conf renames Keel.Bus.CAN.Confinement;

   type Register_File is array (Byte) of Byte;

   type Phase is (Idle, Instruction, Address_Next, Reading, Writing,
                  Mask_Next, Data_Next, Status_Out, Done);

   type Chip_State is record
      Fitted   : Boolean := False;
      Crystal  : Positive := 8_000_000;
      Regs     : Register_File := [others => 0];
      Counts   : Conf.Counters;
      Off_For  : Natural := 0;
      --  The SPI transaction under way
      Now      : Phase := Idle;
      Code     : Byte := 0;
      Pointer  : Byte := 0;
      Mask     : Byte := 0;
      Bytes    : Natural := 0;
      Lows     : Natural := 0;
      RX_Read  : Integer := -1;   --  buffer READ RX BUFFER reads
   end record;

   Chips    : array (Chip_Index) of Chip_State;
   Joined   : Boolean := False;
   Moved    : Natural := 0;
   Time_Now : Keel.Time.Time := 0;

   --  Registers (Table 11-1)
   CANSTAT : constant Byte := 16#0E#;
   CANCTRL : constant Byte := 16#0F#;
   CANINTF : constant Byte := 16#2C#;
   EFLG    : constant Byte := 16#2D#;
   CNF3    : constant Byte := 16#28#;

   function Mode_Bits (C : Chip_State) return Byte is
     (C.Regs (CANSTAT) and 16#E0#);

   --  CANSTAT and CANCTRL appear at every xEh and xFh
   function Folded (A : Byte) return Byte is
     (if (A and 16#0F#) = 16#0E# then CANSTAT
      elsif (A and 16#0F#) = 16#0F# then CANCTRL
      else A and 16#7F#);

   procedure Reset (C : in out Chip_State) is
   begin
      C.Regs := [others => 0];
      C.Regs (CANCTRL) := 16#87#;
      C.Regs (CANSTAT) := 16#80#;
      C.Counts := (0, 0);
      C.Off_For := 0;
   end Reset;

   --  TEC, REC and EFLG from the counts (Register 6-1)
   procedure Show_Counts (C : in out Chip_State) is
      T : constant Natural := C.Counts.TEC;
      R : constant Natural := C.Counts.REC;
      F : Byte := C.Regs (EFLG) and 16#C0#;
   begin
      C.Regs (16#1C#) := Byte (Natural'Min (T, 255));
      C.Regs (16#1D#) := Byte (R);
      if T >= 96 or else R >= 96 then
         F := F or 16#01#;
      end if;
      if R >= 96 then
         F := F or 16#02#;
      end if;
      if T >= 96 then
         F := F or 16#04#;
      end if;
      if R >= 128 then
         F := F or 16#08#;
      end if;
      if T >= 128 then
         F := F or 16#10#;
      end if;
      if T >= 256 then
         F := F or 16#20#;
      end if;
      C.Regs (EFLG) := F;
   end Show_Counts;

   procedure Write_Register (C : in out Chip_State; A, V : Byte) is
      F : constant Byte := Folded (A);
   begin
      if F = CANCTRL then
         C.Regs (CANCTRL) := V;
         --  The mode follows REQOP at once in the model; entering
         --  Configuration mode clears the counters (10.1)
         if (V and 16#E0#) = 16#80# then
            C.Counts := (0, 0);
            Show_Counts (C);
         end if;
         C.Regs (CANSTAT) := (C.Regs (CANSTAT) and 16#1F#)
                             or (V and 16#E0#);
      elsif F = CANSTAT or else F in 16#1C# | 16#1D# then
         null;                     --  read-only
      elsif F in 16#28# .. 16#2A# and then Mode_Bits (C) /= 16#80# then
         null;                     --  CNF only in Configuration mode
      else
         C.Regs (F) := V;
      end if;
   end Write_Register;

   --  READ STATUS (Figure 12-8)
   function Status_Byte (C : Chip_State) return Byte is
      I : constant Byte := C.Regs (CANINTF);
      S : Byte := 0;
   begin
      if (I and 16#01#) /= 0 then S := S or 16#01#; end if;
      if (I and 16#02#) /= 0 then S := S or 16#02#; end if;
      if (C.Regs (16#30#) and 16#08#) /= 0 then S := S or 16#04#; end if;
      if (I and 16#04#) /= 0 then S := S or 16#08#; end if;
      if (C.Regs (16#40#) and 16#08#) /= 0 then S := S or 16#10#; end if;
      if (I and 16#08#) /= 0 then S := S or 16#20#; end if;
      if (C.Regs (16#50#) and 16#08#) /= 0 then S := S or 16#40#; end if;
      if (I and 16#10#) /= 0 then S := S or 16#80#; end if;
      return S;
   end Status_Byte;

   --  One byte in on SI, one out on SO
   function Clock_Byte (C : in out Chip_State; Sent : Byte) return Byte
   is
      Out_Byte : Byte := 16#FF#;
   begin
      C.Bytes := C.Bytes + 1;
      case C.Now is
         when Idle | Done =>
            null;
         when Instruction =>
            C.Code := Sent;
            if Sent = 16#C0# then
               Reset (C);
               C.Now := Done;
            elsif Sent in 16#02# | 16#03# | 16#05# then
               C.Now := Address_Next;
            elsif (Sent and 16#F8#) = 16#40# and then (Sent and 7) <= 5
            then
               --  LOAD TX BUFFER 0100 0abc (Table 12-1)
               C.Pointer := 16#31# + 16#10# * ((Sent and 7) / 2)
                            + 5 * ((Sent and 7) mod 2);
               C.Now := Writing;
            elsif (Sent and 16#F9#) = 16#90# then
               --  READ RX BUFFER 1001 0nm0
               C.RX_Read := Integer ((Sent / 4) and 1);
               C.Pointer := 16#61# + 16#10# * ((Sent / 4) and 1)
                            + 5 * ((Sent / 2) and 1);
               C.Now := Reading;
            elsif (Sent and 16#F8#) = 16#80# then
               --  RTS 1000 0nnn: TXREQ for each buffer named
               for N in 0 .. 2 loop
                  if (Sent and Byte (2**N)) /= 0 then
                     C.Regs (16#30# + 16#10# * Byte (N)) :=
                       C.Regs (16#30# + 16#10# * Byte (N)) or 16#08#;
                  end if;
               end loop;
               C.Now := Done;
            elsif Sent = 16#A0# then
               C.Now := Status_Out;
            else
               C.Now := Done;
            end if;
         when Address_Next =>
            C.Pointer := Sent;
            C.Now := (case C.Code is
                         when 16#03# => Reading,
                         when 16#02# => Writing,
                         when others => Mask_Next);
         when Reading =>
            Out_Byte := C.Regs (Folded (C.Pointer));
            C.Pointer := C.Pointer + 1;
         when Writing =>
            Write_Register (C, C.Pointer, Sent);
            C.Pointer := C.Pointer + 1;
         when Mask_Next =>
            C.Mask := Sent;
            C.Now := Data_Next;
         when Data_Next =>
            declare
               F : constant Byte := Folded (C.Pointer);
               V : constant Byte := (C.Regs (F) and not C.Mask)
                                    or (Sent and C.Mask);
            begin
               --  BIT MODIFY clears CANINTF and EFLG bits directly
               C.Regs (F) := V;
               if F = CANCTRL then
                  Write_Register (C, F, V);
               end if;
            end;
            C.Now := Done;
         when Status_Out =>
            Out_Byte := Status_Byte (C);
      end case;
      return Out_Byte;
   end Clock_Byte;

   ---------
   -- SPI --
   ---------

   procedure Acquire (D : in out Device; Stat : out Keel.Status) is
      C : Chip_State renames Chips (D.N);
   begin
      C.Now := Instruction;
      C.Lows := C.Lows + 1;
      C.RX_Read := -1;
      Stat := Keel.Ok;
   end Acquire;

   procedure Release (D : in out Device) is
      C : Chip_State renames Chips (D.N);
   begin
      --  READ RX BUFFER clears RXnIF when CS rises (12.4)
      if C.RX_Read >= 0 then
         C.Regs (CANINTF) := C.Regs (CANINTF)
           and not Byte (2**C.RX_Read);
      end if;
      C.Now := Idle;
   end Release;

   procedure Write (D : in out Device; Data : Byte_Array) is
      Copy : Byte_Array := Data;
   begin
      Exchange (D, Copy);
   end Write;

   procedure Exchange (D : in out Device; Data : in out Byte_Array) is
      C : Chip_State renames Chips (D.N);
   begin
      for B of Data loop
         B := (if C.Fitted then Clock_Byte (C, B) else 16#FF#);
      end loop;
   end Exchange;

   procedure Start_Stream
     (D     : in out Device;
      From  : Keel.DMA.Region;
      Count : Positive;
      Stat  : out Keel.Status)
   is
      pragma Unreferenced (D, From, Count);
   begin
      Stat := Keel.Not_Supported;
   end Start_Stream;

   procedure Finish_Stream
     (D : in out Device; Done : out Keel.DMA.Receipt)
   is
      pragma Unreferenced (D);
      Nothing : Keel.DMA.Receipt;
   begin
      Done := Nothing;
   end Finish_Stream;

   function Clock return Keel.Time.Time is
   begin
      Time_Now := Time_Now + Keel.Time.Microseconds (10);
      return Time_Now;
   end Clock;

   procedure Wait_Until (Deadline : Keel.Time.Time) is
   begin
      if Deadline > Time_Now then
         Time_Now := Deadline;
      end if;
   end Wait_Until;

   ---------------
   -- The chips --
   ---------------

   procedure Power_On (N : Chip_Index; Crystal : Positive := 8_000_000) is
   begin
      Chips (N).Fitted := True;
      Chips (N).Crystal := Crystal;
      Reset (Chips (N));
   end Power_On;

   procedure Remove (N : Chip_Index) is
   begin
      Chips (N).Fitted := False;
   end Remove;

   procedure Connect (Joined : Boolean) is
   begin
      CAN_Models.Joined := Joined;
   end Connect;

   function Register (N : Chip_Index; Address : Byte) return Byte is
     (Chips (N).Regs (Folded (Address)));
   function Counters (N : Chip_Index) return Conf.Counters is
     (Chips (N).Counts);
   function SPI_Bytes (N : Chip_Index) return Natural is
     (Chips (N).Bytes);
   function Transactions (N : Chip_Index) return Natural is
     (Chips (N).Lows);
   function Delivered return Natural is (Moved);

   ------------
   -- The bus --
   ------------

   --  The transmit buffer a chip sends next: TXREQ set, the highest
   --  TXP, then the highest buffer number (3.2); -1 if none
   function Next_Buffer (C : Chip_State) return Integer is
      Best : Integer := -1;
      Best_P : Integer := -1;
   begin
      for N in 0 .. 2 loop
         declare
            Ctrl : constant Byte := C.Regs (16#30# + 16#10# * Byte (N));
         begin
            if (Ctrl and 16#08#) /= 0
              and then Integer (Ctrl and 3) >= Best_P
            then
               Best := N;
               Best_P := Integer (Ctrl and 3);
            end if;
         end;
      end loop;
      return Best;
   end Next_Buffer;

   --  The frame in transmit buffer N, from its registers
   function Buffer_Frame (C : Chip_State; N : Natural) return Frame is
      B   : constant Byte := 16#31# + 16#10# * Byte (N);
      SIDH : constant Natural := Natural (C.Regs (B));
      SIDL : constant Natural := Natural (C.Regs (B + 1));
      Top  : constant Natural := SIDH * 8 + SIDL / 32;
      DLC  : constant Byte := C.Regs (B + 4);
      F    : Frame;
   begin
      if (SIDL / 8) mod 2 = 1 then
         F.Id := Ext (Extended_Id
                        (Top * 2**18 + (SIDL mod 4) * 2**16
                         + Natural (C.Regs (B + 2)) * 256
                         + Natural (C.Regs (B + 3))));
      else
         F.Id := Std (Standard_Id (Top));
      end if;
      F.Remote := (DLC and 16#40#) /= 0;
      F.Length := Natural'Min (Natural (DLC and 16#0F#), 8);
      for I in Payload'Range loop
         F.Data (I) := C.Regs (B + 5 + Byte (I));
      end loop;
      return F;
   end Buffer_Frame;

   --  Store F in a receive buffer as the chip does (4.0): RXB0 if
   --  it is free, else RXB1 if BUKT lets it roll over; else an
   --  overrun. A standard frame's RTR goes in SRR, an extended
   --  frame's in RXBnDLC.
   procedure Store (C : in out Chip_State; F : Frame) is
      Buffer : Integer := -1;
   begin
      if (C.Regs (CANINTF) and 16#01#) = 0 then
         Buffer := 0;
      elsif (C.Regs (16#60#) and 16#04#) /= 0
        and then (C.Regs (CANINTF) and 16#02#) = 0
      then
         Buffer := 1;
      end if;
      if Buffer < 0 then
         C.Regs (EFLG) := C.Regs (EFLG)
           or (if (C.Regs (16#60#) and 16#04#) /= 0 then 16#80#
               else 16#40#);
         return;
      end if;
      declare
         B : constant Byte := 16#61# + 16#10# * Byte (Buffer);
      begin
         case F.Id.Kind is
            when Standard_Format =>
               C.Regs (B) := Byte (F.Id.Base / 8);
               C.Regs (B + 1) := Byte (F.Id.Base mod 8) * 32
                 + (if F.Remote then 16#10# else 0);
               C.Regs (B + 2) := 0;
               C.Regs (B + 3) := 0;
               C.Regs (B + 4) := Byte (F.Length);
            when Extended_Format =>
               declare
                  Top : constant Natural := Natural (F.Id.Full / 2**18);
                  Low : constant Natural := Natural (F.Id.Full mod 2**18);
               begin
                  C.Regs (B) := Byte (Top / 8);
                  C.Regs (B + 1) := Byte ((Top mod 8) * 32 + 8 + Low / 2**16);
                  C.Regs (B + 2) := Byte ((Low / 256) mod 256);
                  C.Regs (B + 3) := Byte (Low mod 256);
                  C.Regs (B + 4) := Byte (F.Length)
                    + (if F.Remote then 16#40# else 0);
               end;
         end case;
         for I in Payload'Range loop
            C.Regs (B + 5 + Byte (I)) :=
              (if F.Remote or else I >= F.Length then 16#AA#
               else F.Data (I));
         end loop;
         C.Regs (CANINTF) := C.Regs (CANINTF) or Byte (2**Buffer);
      end;
   end Store;

   procedure Finish (C : in out Chip_State; N : Natural) is
      Ctrl : constant Byte := 16#30# + 16#10# * Byte (N);
   begin
      C.Regs (Ctrl) := C.Regs (Ctrl) and not 16#38#;
      C.Regs (CANINTF) := C.Regs (CANINTF) or Byte (2**(2 + N));
   end Finish;

   procedure Apply (C : in out Chip_State; E : Conf.Event) is
   begin
      Conf.Apply (C.Counts, E);
      Show_Counts (C);
   end Apply;

   --  TQ = 2 x (BRP + 1) / FOSC; PS2 from CNF3, BTLMODE being set
   --  (5.3, Registers 5-1 to 5-3)
   function Rate (C : Chip_State) return Natural is
      BRP    : constant Natural := Natural (C.Regs (CNF3 + 2) and 16#3F#);
      Prop   : constant Natural := Natural (C.Regs (CNF3 + 1) and 7) + 1;
      Phase1 : constant Natural :=
        Natural ((C.Regs (CNF3 + 1) / 8) and 7) + 1;
      Phase2 : constant Natural := Natural (C.Regs (CNF3) and 7) + 1;
   begin
      return C.Crystal / (2 * (BRP + 1) * (1 + Prop + Phase1 + Phase2));
   end Rate;

   function Same_Timing (A, B : Chip_State) return Boolean is
     (Rate (A) = Rate (B));

   function Bit_Rate_Of (N : Chip_Index) return Natural is
     (Rate (Chips (N)));

   procedure Step is
      Want : array (Chip_Index) of Integer := [others => -1];
   begin
      --  Bus-off chips count down to recovery; loopback chips take
      --  their own frames back
      for N in Chip_Index loop
         declare
            C : Chip_State renames Chips (N);
         begin
            if C.Fitted and then Conf.State (C.Counts) = Bus_Off then
               C.Off_For := C.Off_For + 1;
               if C.Off_For >= Recovery_Steps then
                  Apply (C, Conf.Recovered);
                  C.Off_For := 0;
               end if;
            elsif C.Fitted and then Mode_Bits (C) = 16#40# then
               declare
                  B : constant Integer := Next_Buffer (C);
               begin
                  if B >= 0 then
                     Store (C, Buffer_Frame (C, B));
                     Finish (C, B);
                  end if;
               end;
            elsif C.Fitted and then Mode_Bits (C) = 16#00# then
               Want (N) := Next_Buffer (C);
            end if;
         end;
      end loop;

      --  Arbitration between the chips with a frame waiting
      declare
         Sender : Integer := -1;
      begin
         for N in Chip_Index loop
            if Want (N) >= 0
              and then (Sender < 0
                        or else not Joined
                        or else Wins
                          (Buffer_Frame (Chips (N), Want (N)),
                           Buffer_Frame (Chips (Chip_Index (Sender)),
                                         Want (Chip_Index (Sender)))))
            then
               if Sender >= 0 and then Joined then
                  --  The loser saw a dominant bit it didn't send
                  Chips (Chip_Index (Sender)).Regs
                    (16#30# + 16#10# * Byte (Want (Chip_Index (Sender))))
                    := Chips (Chip_Index (Sender)).Regs
                       (16#30# + 16#10#
                        * Byte (Want (Chip_Index (Sender)))) or 16#20#;
               end if;
               Sender := Integer (N);
            end if;
         end loop;
         if Sender < 0 then
            return;
         end if;
         declare
            S     : Chip_State renames Chips (Chip_Index (Sender));
            B     : constant Natural := Natural (Want (Chip_Index (Sender)));
            Other : constant Chip_Index :=
              (if Sender = 1 then 2 else 1);
            R     : Chip_State renames Chips (Other);
            Hears : constant Boolean :=
              Joined and then R.Fitted
              and then Conf.State (R.Counts) /= Bus_Off
              and then Mode_Bits (R) in 16#00# | 16#60#;
         begin
            if Hears and then not Same_Timing (S, R) then
               --  The other node's bits don't line up: it flags an
               --  error, and the sender sees it
               S.Regs (16#30# + 16#10# * Byte (B)) :=
                 S.Regs (16#30# + 16#10# * Byte (B)) or 16#10#;
               Apply (S, Conf.Transmit_Error);
               Apply (R, Conf.Receive_Error);
            elsif Hears and then Mode_Bits (R) = 16#00# then
               Store (R, Buffer_Frame (S, B));
               Finish (S, B);
               Apply (S, Conf.Sent);
               Apply (R, Conf.Received);
               Moved := Moved + 1;
            else
               --  Nobody acknowledges: an ACK error, retried
               S.Regs (16#30# + 16#10# * Byte (B)) :=
                 S.Regs (16#30# + 16#10# * Byte (B)) or 16#10#;
               Apply (S, Conf.Unacknowledged);
            end if;
         end;
      end;
   end Step;
end CAN_Models;
