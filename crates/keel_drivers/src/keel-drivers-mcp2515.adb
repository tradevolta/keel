--  SPDX-License-Identifier: Apache-2.0
package body Keel.Drivers.MCP2515
  with SPARK_Mode
is
   use type Keel.Time.Time;
   use type Keel.Bus.SPI.Byte;

   -------------------------------
   -- Identifiers and buffers --
   -------------------------------

   procedure Id_Round_Trip (Id : Identifier) is
      B : constant Id_Bytes := Pack_Id (Id);
   begin
      case Id.Kind is
         when Standard_Format =>
            pragma Assert (Top_Bits (B) = Natural (Id.Base));
         when Extended_Format =>
            declare
               X    : constant Natural := Natural (Id.Full);
               Top  : constant Natural := X / 2**18;
               Low  : constant Natural := X mod 2**18;
               High : constant Natural := Low / 2**16;
               Mid  : constant Natural := Low mod 2**16;
            begin
               pragma Assert (X = Top * 2**18 + Low);
               pragma Assert (Low = High * 2**16 + Mid);
               pragma Assert (High <= 3);
               pragma Assert (Natural (B (0)) = Top / 8);
               pragma Assert
                 (Natural (B (1)) = Top mod 8 * 32 + EXIDE + High);
               pragma Assert (Natural (B (1)) / EXIDE mod 2 = 1);
               pragma Assert (Natural (B (1)) / 32 = Top mod 8);
               pragma Assert (Natural (B (1)) mod 4 = High);
               pragma Assert (Top_Bits (B) = Top);
               pragma Assert (X / 256 mod 256 = Mid / 256);
               pragma Assert (X mod 256 = Mid mod 256);
               pragma Assert
                 (Natural (B (2)) * 256 + Natural (B (3)) = Mid);
               pragma Assert
                 (Top_Bits (B) * 2**18 + Natural (B (1)) mod 4 * 2**16
                  + Natural (B (2)) * 256 + Natural (B (3)) = X);
            end;
      end case;
   end Id_Round_Trip;

   function TX_Image (F : Frame) return Buffer_Bytes is
      Id : constant Id_Bytes := Pack_Id (F.Id);
      B  : Buffer_Bytes := [others => 0];
   begin
      B (0 .. 3) := Byte_Array (Id);
      B (4) := Byte (F.Length) + (if F.Remote then RTR_Bit else 0);
      for I in Payload'Range loop
         B (5 + I) := F.Data (I);
      end loop;
      return B;
   end TX_Image;

   function From_RX_Image (B : Buffer_Bytes) return Frame is
      Id  : constant Identifier := Unpack_Id ([B (0), B (1), B (2), B (3)]);
      F   : Frame :=
        (Id     => Id,
         Remote => (if Id.Kind = Standard_Format
                    then (B (1) and SRR_Bit) /= 0
                    else (B (4) and RTR_Bit) /= 0),
         Length => Natural'Min (Natural (B (4) and 16#0F#), 8),
         Data   => [others => 0]);
   begin
      if not F.Remote then
         for I in 0 .. F.Length - 1 loop
            pragma Loop_Invariant
              (for all J in Payload'Range =>
                 (if J >= I then F.Data (J) = 0));
            F.Data (I) := B (5 + I);
         end loop;
      end if;
      return F;
   end From_RX_Image;

   --  READ STATUS's TXREQ bits, and RTS's buffer bits (Table 12-1)
   type Buffer_Bits is array (0 .. 2) of Byte;
   TXREQ_Bit : constant Buffer_Bits := [16#04#, 16#10#, 16#40#];
   RTS_Bit   : constant Buffer_Bits := [16#01#, 16#02#, 16#04#];

   -------------------
   -- SPI transfers --
   -------------------

   --  One instruction: take the bus, exchange Data, give it back
   procedure Transfer
     (D : in out Link.Device; Data : in out Byte_Array; Done : out Boolean)
   is
      Stat : Keel.Status;
   begin
      Link.Acquire (D, Stat);
      Done := Stat = Keel.Ok;
      if Done then
         Link.Exchange (D, Data);
         Link.Release (D);
      end if;
   end Transfer;

   procedure Read_Register
     (D : in out Link.Device; Address : Byte; Value : out Byte;
      Done : out Boolean)
   is
      Data : Byte_Array (0 .. 2) := [READ_Code, Address, 0];
   begin
      Transfer (D, Data, Done);
      Value := Data (2);
   end Read_Register;

   procedure Write_Registers
     (D : in out Link.Device; Address : Byte; Values : Byte_Array;
      Done : out Boolean)
     with Pre => Values'Length in 1 .. 16
   is
      Data : Byte_Array (0 .. Values'Length + 1) := [others => 0];
   begin
      Data (0) := WRITE_Code;
      Data (1) := Address;
      Data (2 .. Data'Last) := Values;
      Transfer (D, Data, Done);
   end Write_Registers;

   procedure Modify
     (D : in out Link.Device; Address, Mask, Value : Byte;
      Done : out Boolean)
   is
      Data : Byte_Array (0 .. 3) := [BIT_MODIFY_Code, Address, Mask, Value];
   begin
      Transfer (D, Data, Done);
   end Modify;

   procedure Read_Status
     (D : in out Link.Device; Value : out Byte; Done : out Boolean)
   is
      Data : Byte_Array (0 .. 1) := [READ_STATUS_Code, 0];
   begin
      Transfer (D, Data, Done);
      Value := Data (1);
   end Read_Status;

   --  Wait up to Ms milliseconds for CANSTAT.OPMOD to show Want
   procedure Wait_For_Mode
     (D : in out Link.Device; Want : Byte; Ms : Positive;
      Done : out Boolean)
     with Pre => Ms <= 1_000
   is
      Start    : constant Keel.Time.Time :=
        Keel.Time.Time'Min (Timer.Clock, Keel.Time.Max_Clock);
      Deadline : constant Keel.Time.Time :=
        Start + Keel.Time.Milliseconds (Ms);
      Value    : Byte;
      Read_Ok  : Boolean;
   begin
      loop
         Read_Register (D, CANSTAT, Value, Read_Ok);
         Done := Read_Ok and then (Value and 16#E0#) = Want;
         exit when Done or else Timer.Clock > Deadline;
      end loop;
   end Wait_For_Mode;

   -----------
   -- Start --
   -----------

   procedure Start
     (C       : in out Chip;
      D       : in out Link.Device;
      Crystal : Clock_Hz;
      Rate    : Bit_Rate;
      Run     : Mode;
      Stat    : out Keel.Status)
   is
      Reset : Byte_Array (0 .. 0) := [RESET_Code];
      T     : Bit_Timing;
      Found : Boolean;
      Done  : Boolean;
   begin
      C.Is_Started := False;
      Solve (MCP2515_Limits, Crystal, Rate, Recommended_Sample_Point,
             T, Found);
      if not Found then
         Stat := Keel.Not_Supported;
         return;
      end if;

      --  RESET puts the chip in Configuration mode (12.2), once its
      --  oscillator has run 128 cycles (8.1): a few microseconds
      Transfer (D, Reset, Done);
      if not Done then
         Stat := Keel.In_Use;
         return;
      end if;
      Timer.Wait_Until
        (Keel.Time.Time'Min (Timer.Clock, Keel.Time.Max_Clock)
         + Keel.Time.Milliseconds (1));
      Wait_For_Mode (D, Configuration_Code, 10, Done);
      if not Done then
         Stat := Keel.Timeout;
         return;
      end if;

      declare
         Cfg : constant Config_Bytes := Config_Of (T);
         --  CNF3, CNF2, CNF1, then CANINTE: RX0IE and RX1IE, so INT
         --  is low while a frame waits
         Timing_And_Int : constant Byte_Array (0 .. 3) :=
           [Cfg.CNF3, Cfg.CNF2, Cfg.CNF1, 16#03#];
         --  RXM = 11, filters and masks off; RXB0's BUKT rolls over
         RX0 : constant Byte_Array (0 .. 0) := [16#64#];
         RX1 : constant Byte_Array (0 .. 0) := [16#60#];
         --  REQOP, and CLKOUT off
         Ctrl : constant Byte_Array (0 .. 0) := [Mode_Code (Run)];
         All_Done : Boolean;
      begin
         Write_Registers (D, CNF3, Timing_And_Int, All_Done);
         Write_Registers (D, RXB0CTRL, RX0, Done);
         All_Done := All_Done and Done;
         Write_Registers (D, RXB1CTRL, RX1, Done);
         All_Done := All_Done and Done;
         Write_Registers (D, CANCTRL, Ctrl, Done);
         if not (All_Done and Done) then
            Stat := Keel.In_Use;
            return;
         end if;
      end;
      Wait_For_Mode (D, Mode_Code (Run), 10, Done);
      if not Done then
         Stat := Keel.Timeout;
         return;
      end if;
      C.Timing := T;
      C.Running := Run;
      C.Is_Started := True;
      Stat := Keel.Ok;
   end Start;

   ----------
   -- Send --
   ----------

   procedure Send
     (C    : in out Chip;
      D    : in out Link.Device;
      F    : Frame;
      Stat : out Keel.Bus.CAN.Status)
   is
      S     : Byte;
      Flags : Byte;
      Done  : Boolean;
   begin
      Read_Register (D, EFLG, Flags, Done);
      if not Done then
         Stat := No_Controller;
         return;
      elsif (Flags and 16#20#) /= 0 then
         Stat := Off_Bus;
         return;
      end if;
      Read_Status (D, S, Done);
      if not Done then
         Stat := No_Controller;
         return;
      end if;
      --  READ STATUS: TXREQ of TXB0, TXB1 and TXB2 in bits 2, 4, 6
      for N in 0 .. 2 loop
         if (S and TXREQ_Bit (N)) = 0 then
            declare
               Image : constant Buffer_Bytes := TX_Image (F);
               Load  : Byte_Array (0 .. 13) := [others => 0];
               Go    : Byte_Array (0 .. 0) := [RTS_Code + RTS_Bit (N)];
            begin
               Load (0) := Byte (LOAD_TX_Code + 2 * N);
               Load (1 .. 13) := Image;
               Transfer (D, Load, Done);
               if Done then
                  Transfer (D, Go, Done);
               end if;
               if Done and then C.Sent < Natural'Last then
                  C.Sent := C.Sent + 1;
               end if;
               Stat := (if Done then Ok else No_Controller);
               return;
            end;
         end if;
      end loop;
      Stat := Full;
   end Send;

   -------------
   -- Receive --
   -------------

   procedure Receive
     (C   : in out Chip;
      D   : in out Link.Device;
      F   : out Frame;
      Got : out Boolean)
   is
      S    : Byte;
      Done : Boolean;
   begin
      F := (Id => Std (0), others => <>);
      Got := False;
      Read_Status (D, S, Done);
      --  READ STATUS: RX0IF in bit 0, RX1IF in bit 1
      if not Done or else (S and 16#03#) = 0 then
         return;
      end if;
      declare
         Data : Byte_Array (0 .. 13) := [others => 0];
      begin
         Data (0) := (if (S and 16#01#) /= 0 then READ_RX_Code
                      else READ_RX_Code + 4);
         Transfer (D, Data, Done);
         if Done then
            F := From_RX_Image (Data (1 .. 13));
            Got := True;
            if C.Received < Natural'Last then
               C.Received := C.Received + 1;
            end if;
         end if;
      end;
   end Receive;

   -----------
   -- Check --
   -----------

   procedure Check
     (C : in out Chip;
      D : in out Link.Device;
      H : out Health)
   is
      Counts : Byte_Array (0 .. 3) := [READ_Code, TEC_Reg, 0, 0];
      Flags  : Byte;
      Done   : Boolean;
   begin
      H := (others => <>);
      Transfer (D, Counts, Done);
      if not Done then
         return;
      end if;
      Read_Register (D, EFLG, Flags, Done);
      if not Done then
         return;
      end if;
      H := (State   => (if (Flags and 16#20#) /= 0 then Bus_Off
                        elsif (Flags and 16#18#) /= 0 then Error_Passive
                        else Error_Active),
            TEC     => Natural (Counts (2)),
            REC     => Natural (Counts (3)),
            Warning => (Flags and 16#01#) /= 0);
      --  RX0OVR, RX1OVR: a frame was lost; the flags stay until
      --  cleared (Register 6-1)
      if (Flags and 16#C0#) /= 0 then
         if C.Lost < Natural'Last - 1 then
            C.Lost := C.Lost
              + (if (Flags and 16#80#) /= 0 then 1 else 0)
              + (if (Flags and 16#40#) /= 0 then 1 else 0);
         end if;
         Modify (D, EFLG, 16#C0#, 0, Done);
      end if;
   end Check;
end Keel.Drivers.MCP2515;
