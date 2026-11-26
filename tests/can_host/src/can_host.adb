--  SPDX-License-Identifier: Apache-2.0
--  Vol 2 Chapter 2 on the host: the bit timing both controllers get,
--  arbitration bit by bit, a frame's bits against sigrok's CAN
--  decoder, the FDCAN's message RAM words, and the MCP2515 driver
--  against a model of the chip, alone, in loopback and on a bus
--  with a second one: the counters climbing, error passive, bus-off
--  and back.
with Ada.Command_Line;
with Ada.Directories;
with Ada.Text_IO;              use Ada.Text_IO;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with GNAT.OS_Lib;
with Interfaces;               use Interfaces;
with Keel;
with Keel.Bus.CAN;             use Keel.Bus.CAN;
with Keel.Bus.CAN.Bits;        use Keel.Bus.CAN.Bits;
with Keel.Bus.CAN.Confinement;
with Keel.Bus.CAN.Elements;
with Keel.Drivers.MCP2515;
with Models;
with Telemetry;

procedure CAN_Host is
   use type Keel.Status;
   package Conf renames Keel.Bus.CAN.Confinement;
   package Chip is new Keel.Drivers.MCP2515 (Models.Link, Models.Timer);
   use type Chip.Config_Bytes;
   use type Conf.Counters;
   use type GNAT.OS_Lib.String_Access;

   Failures : Natural := 0;

   procedure Check (Name : String; OK : Boolean) is
   begin
      Put_Line ((if OK then "ok: " else "FAIL: ") & Name);
      if not OK then
         Failures := Failures + 1;
      end if;
   end Check;

   function Img (N : Integer) return String is
      S : constant String := N'Image;
   begin
      return (if N < 0 then S else S (S'First + 1 .. S'Last));
   end Img;

   function Hex (N : Unsigned_32; Digits_Shown : Positive) return String is
      H : constant String := "0123456789abcdef";
      S : String (1 .. Digits_Shown);
      V : Unsigned_32 := N;
   begin
      for I in reverse S'Range loop
         S (I) := H (Natural (V mod 16) + 1);
         V := V / 16;
      end loop;
      return S;
   end Hex;

   function Pad (S : String; Width : Natural) return String is
     (if S'Length >= Width then S
      else [1 .. Width - S'Length => ' '] & S);

   ------------
   -- Timing --
   ------------

   procedure Timing is
      type Rate_List is array (Positive range <>) of Bit_Rate;
      Rates : constant Rate_List := [125_000, 250_000, 500_000, 1_000_000];

      procedure Table (Name : String; L : Timing_Limits; Clock : Clock_Hz)
      is
         T     : Bit_Timing;
         Found : Boolean;
      begin
         Put_Line (Name & " from " & Img (Clock / 1_000_000) & " MHz:");
         Put_Line ("  rate     pre  tq prop ph1 ph2 sjw  sample");
         for R of Rates loop
            Solve (L, Clock, R, Recommended_Sample_Point, T, Found);
            if Found then
               Put_Line
                 (Pad (Img (R / 1_000), 6) & "k"
                  & Pad (Img (T.Prescaler), 6) & Pad (Img (Quanta (T)), 4)
                  & Pad (Img (T.Prop), 5) & Pad (Img (T.Phase1), 4)
                  & Pad (Img (T.Phase2), 4) & Pad (Img (T.SJW), 4)
                  & Pad (Img (Sample_Point (T) / 10), 6) & "."
                  & Img (Sample_Point (T) mod 10) & "%");
               Check (Name & Integer'Image (R / 1_000)
                      & "k: valid and exact",
                      Valid (L, T) and then Exact (Clock, R, T));
            else
               Put_Line (Pad (Img (R / 1_000), 6) & "k  none exact");
            end if;
         end loop;
      end Table;

      T     : Bit_Timing;
      Found : Boolean;
   begin
      Table ("MCP2515", MCP2515_Limits, 8_000_000);
      Table ("MCP2515", MCP2515_Limits, 16_000_000);
      Table ("FDCAN", FDCAN_Limits, 24_000_000);

      Solve (MCP2515_Limits, 8_000_000, 125_000, 875, T, Found);
      Check ("8 MHz, 125k: BRP 1, PRSEG 5, PHSEG1 8, PHSEG2 2",
             Found and then T = (4, 5, 8, 2, 2));
      declare
         C : constant Chip.Config_Bytes := Chip.Config_Of (T);
      begin
         Check ("8 MHz, 125k: CNF1 41h, CNF2 BCh, CNF3 01h",
                C = (16#41#, 16#BC#, 16#01#));
      end;
      Solve (MCP2515_Limits, 8_000_000, 500_000, 875, T, Found);
      Check ("8 MHz, 500k: 8 quanta, PS2 at its minimum of 2, 75%",
             Found and then Quanta (T) = 8 and then T.Phase2 = 2
             and then Sample_Point (T) = 750);
      Solve (MCP2515_Limits, 8_000_000, 1_000_000, 875, T, Found);
      Check ("8 MHz, 1M: no bit of 5 or more quanta", not Found);
      Solve (FDCAN_Limits, 24_000_000, 125_000, 875, T, Found);
      Check ("FDCAN 24 MHz, 125k: prescaler 3, 64 quanta, 87.5%",
             Found and then T.Prescaler = 3 and then Quanta (T) = 64
             and then T.Phase1 = 55 and then T.Phase2 = 8
             and then T.SJW = 8);
      --  STM32CubeG4's FDCAN_Classic_Frame_Networking example sets
      --  NominalSyncJumpWidth 16, TimeSeg1 63, TimeSeg2 16
      Check ("FDCAN limits take Cube's example, 1 + 63 + 16 quanta",
             Valid (FDCAN_Limits, (1, 0, 63, 16, 16)));
      Check ("MCP2515 limits refuse PS2 of 1 and SJW above PS2",
             not Valid (MCP2515_Limits, (4, 5, 9, 1, 1))
             and then not Valid (MCP2515_Limits, (4, 5, 8, 2, 3)));
   end Timing;

   -----------------
   -- Arbitration --
   -----------------

   --  Frames on one wire: each node sends its bits, the bus is the
   --  AND of them (dominant 0 wins), and a node that reads back a
   --  dominant bit where it sent a recessive one stops
   function Bitwise_Winner (A, B : Frame) return Natural is
      FA, FB : Frame_Bits;
      LA, LB : Natural;
   begin
      Encode (A, True, FA, LA);
      Encode (B, True, FB, LB);
      for I in 1 .. Natural'Min (LA, LB) loop
         if FA (I) /= FB (I) then
            return (if not FA (I) then 1 else 2);
         end if;
      end loop;
      return 0;
   end Bitwise_Winner;

   procedure Arbitration is
      Seed : Unsigned_32 := 16#2545_F491#;
      function Next return Unsigned_32 is
      begin
         Seed := Seed xor Shift_Left (Seed, 13);
         Seed := Seed xor Shift_Right (Seed, 17);
         Seed := Seed xor Shift_Left (Seed, 5);
         return Seed;
      end Next;
      function Random_Frame return Frame is
         V : constant Unsigned_32 := Next;
         F : Frame;
      begin
         if V mod 2 = 0 then
            F.Id := Std (Standard_Id (Next mod 16#7F0#));
         else
            F.Id := Ext (Extended_Id (Next mod 16#1FC0_0000#));
         end if;
         --  Often the same base identifier, to meet SRR and IDE
         if V mod 7 = 0 then
            F.Id := Ext (Extended_Id ((V / 8 mod 16#7F0#) * 2**18
                                      + Next mod 2**18));
         end if;
         F.Remote := V mod 5 = 0;
         F.Length := Natural (Next mod 9);
         for I in 0 .. F.Length - 1 loop
            F.Data (I) := Unsigned_8 (Next mod 256);
         end loop;
         return F;
      end Random_Frame;
      Agree : Natural := 0;
      Tried : Natural := 0;
      A, B  : Frame;
   begin
      Check ("std 100h beats ext 04000000h, the same base identifier",
             Wins ((Id => Std (16#100#), others => <>),
                   (Id => Ext (16#100# * 2**18), others => <>))
             and then Bitwise_Winner
               ((Id => Std (16#100#), others => <>),
                (Id => Ext (16#100# * 2**18), others => <>)) = 1);
      Check ("a data frame beats a remote frame with its identifier",
             Wins ((Id => Std (16#321#), Remote => False, others => <>),
                   (Id => Std (16#321#), Remote => True, others => <>)));
      for I in 1 .. 20_000 loop
         A := Random_Frame;
         B := Random_Frame;
         if Key (A.Id, A.Remote) /= Key (B.Id, B.Remote) then
            Tried := Tried + 1;
            if Bitwise_Winner (A, B) = (if Wins (A, B) then 1 else 2) then
               Agree := Agree + 1;
            end if;
         end if;
      end loop;
      Check ("Key agrees with the wire in" & Agree'Image & " of"
             & Tried'Image & " random pairs", Agree = Tried);
   end Arbitration;

   ----------------------------------------
   -- Frame bits, and sigrok's decoder --
   ----------------------------------------

   procedure Frame_Bits_Test is
      Nine : constant String := "123456789";
      Bits_Of_Nine : Bit_Array (1 .. 72);
      B    : Frame_Bits;
      Last : Natural;
   begin
      --  CRC-15/CAN in Greg Cook's catalogue of parametrised CRC
      --  algorithms: check = 0x059E, the CRC of "123456789"
      for I in Nine'Range loop
         for J in 0 .. 7 loop
            Bits_Of_Nine ((I - 1) * 8 + J + 1) :=
              (Character'Pos (Nine (I)) / 2**(7 - J)) mod 2 = 1;
         end loop;
      end loop;
      Check ("CRC of ""123456789"" is 059Eh, the catalogue's check",
             CRC (Bits_Of_Nine) = 16#059E#);
      --  ID 0 and eight zero bytes: 98 bits from SOF to the CRC, and
      --  as many stuff bits as a frame of that length can have, one
      --  for every four bits after the first five (Last - 98 - 10)
      Encode ((Id => Std (0), Length => 8, others => <>), True, B, Last);
      Check ("std 000h, eight zero bytes:" & Natural'Image (Last - 108)
             & " stuff bits," & Last'Image & " bits in all",
             Last = 98 + 16 + 10);
   end Frame_Bits_Test;

   type Frame_List is array (Positive range <>) of Frame;

   --  libsigrokdecode 0.5.3's CAN decoder reads a remote frame's DLC
   --  as that many data bytes, so the remote frames here have DLC 0
   Sigrok_Frames : constant Frame_List :=
     [(Id => Std (16#123#), Length => 3,
       Data => [16#11#, 16#22#, 16#33#, others => 0], others => <>),
      (Id => Std (16#7EF#), Remote => True, Length => 0, others => <>),
      (Id => Std (0), Length => 8, others => <>),
      (Id => Ext (16#1ABC_DEF#), Length => 8,
       Data => [1, 2, 3, 4, 5, 6, 7, 8], others => <>),
      (Id => Ext (16#1FBF_FFFF#), Remote => True, Length => 0,
       others => <>),
      (Id => Std (16#101#), Length => 8,
       Data => [16#E6#, 16#08#, 16#5A#, 16#11#, 16#45#, 16#8B#, 16#01#,
                16#2A#], others => <>),
      (Id => Std (16#701#), Length => 7,
       Data => [0, 0, 0, 16#E8#, 16#03#, 0, 0, others => 0],
       others => <>)];

   Samples_Per_Bit : constant := 8;
   Sample_Rate     : constant := 1_000_000;   --  125 kbit/s

   procedure Write_Capture (Path : String) is
      package S renames Ada.Streams.Stream_IO;
      F : S.File_Type;
      procedure Level (High : Boolean; Bits : Positive := 1) is
      begin
         for I in 1 .. Bits * Samples_Per_Bit loop
            S.Write (F, [1 => (if High then 1 else 0)]);
         end loop;
      end Level;
      B    : Frame_Bits;
      Last : Natural;
   begin
      S.Create (F, S.Out_File, Path);
      Level (True, 20);
      for Fr of Sigrok_Frames loop
         Encode (Fr, True, B, Last);
         for I in 1 .. Last loop
            Level (B (I));
         end loop;
         Level (True, 3 + 10);    --  intermission, and some idle
      end loop;
      S.Close (F);
   end Write_Capture;

   --  What sigrok said about one frame
   type Decoded is record
      Id       : Natural := 0;
      Full     : Integer := -1;
      Remote   : Boolean := False;
      DLC      : Natural := 0;
      Data     : Payload := [others => 0];
      Count    : Natural := 0;
      CRC_Seen : Integer := -1;
   end record;

   type Name is access constant String;
   Field_Names : constant array (1 .. 15) of Name :=
     [new String'("Start of frame"), new String'("Identifier:"),
      new String'("Identifier extension bit"),
      new String'("Extended Identifier"), new String'("Full Identifier"),
      new String'("Substitute remote request: 1"),
      new String'("Reserved bit"), new String'("Remote transmission"),
      new String'("Data length code"), new String'("Data byte"),
      new String'("CRC-15 sequence"), new String'("CRC delimiter: 1"),
      new String'("ACK slot: ACK"), new String'("ACK delimiter: 1"),
      new String'("End of frame")];

   procedure Sigrok is
      use Ada.Strings.Fixed;
      --  Beside bin/, wherever the test is run from
      Dir     : constant String :=
        Ada.Directories.Containing_Directory
          (Ada.Directories.Containing_Directory
             (GNAT.OS_Lib.Normalize_Pathname (Ada.Command_Line.Command_Name)))
        & "/sigrok";
      Capture : constant String := Dir & "/frames.bin";
      Report  : constant String := Dir & "/decoded.txt";
      Cli     : GNAT.OS_Lib.String_Access :=
        GNAT.OS_Lib.Locate_Exec_On_Path ("sigrok-cli");
      Args    : GNAT.OS_Lib.Argument_List_Access;
      Ok      : Boolean;
      Code    : Integer;
      Got     : array (Sigrok_Frames'Range) of Decoded;
      N       : Natural := 0;
      Strange : Natural := 0;
      File    : File_Type;

      function After (Line, Key : String) return String is
        (Line (Index (Line, Key) + Key'Length .. Line'Last));
      function Number (S : String) return Natural is
        (Natural'Value (S (S'First .. Index (S & " ", " ") - 1)));
      function Hex_Value (S : String) return Natural is
        (Natural'Value ("16#" & S (S'First + 2 .. S'Last) & "#"));
      --  The fields a good frame shows; anything else is a warning
      function Known (T : String) return Boolean is
        (for some K of Field_Names => Index (T, K.all) = T'First);
   begin
      if Cli = null then
         Put_Line ("skipped: sigrok-cli not on PATH; the bits go"
                   & " unchecked by its decoder");
         return;
      end if;
      if not GNAT.OS_Lib.Is_Directory (Dir) then
         GNAT.OS_Lib.Spawn
           (GNAT.OS_Lib.Locate_Exec_On_Path ("mkdir").all,
            [1 => new String'(Dir)], Ok);
      end if;
      Write_Capture (Capture);
      Args := new GNAT.OS_Lib.Argument_List'
        [new String'("-i"), new String'(Capture),
         new String'("-I"),
         new String'("binary:numchannels=1:samplerate="
                     & Img (Sample_Rate)),
         new String'("-P"),
         new String'("can:can_rx=0:nominal_bitrate=125000"),
         new String'("-A"), new String'("can=fields:warnings")];
      GNAT.OS_Lib.Spawn (Cli.all, Args.all, Report, Ok, Code);
      GNAT.OS_Lib.Free (Cli);
      Check ("sigrok-cli decoded the capture", Ok and then Code = 0);
      Open (File, In_File, Report);
      while not End_Of_File (File) loop
         declare
            L : constant String := Get_Line (File);
            T : constant String :=
              (if Index (L, ": ") > 0 then After (L, ": ") else L);
         begin
            if not Known (T) then
               Strange := Strange + 1;
               Put_Line ("  sigrok: " & T);
            end if;
            if Index (T, "Start of frame") = T'First then
               N := N + 1;
            elsif N in Got'Range then
               declare
                  D : Decoded renames Got (N);
               begin
                  if Index (T, "Identifier: ") = T'First then
                     D.Id := Number (After (T, "Identifier: "));
                  elsif Index (T, "Full Identifier: ") = T'First then
                     D.Full := Number (After (T, "Full Identifier: "));
                  elsif Index (T, "Remote transmission request: ")
                        = T'First
                  then
                     D.Remote := Index (T, "remote frame") > 0;
                  elsif Index (T, "Data length code: ") = T'First then
                     D.DLC := Number (After (T, "Data length code: "));
                  elsif Index (T, "Data byte ") = T'First then
                     D.Data (D.Count) :=
                       Unsigned_8 (Hex_Value (After (T, ": ")));
                     D.Count := D.Count + 1;
                  elsif Index (T, "CRC-15 sequence: ") = T'First then
                     D.CRC_Seen :=
                       Hex_Value (After (T, "CRC-15 sequence: "));
                  end if;
               end;
            end if;
         end;
      end loop;
      Close (File);
      Check ("sigrok found" & N'Image & " frames, no warnings",
             N = Sigrok_Frames'Length and then Strange = 0);
      for I in Sigrok_Frames'Range loop
         declare
            F : Frame renames Sigrok_Frames (I);
            D : Decoded renames Got (I);
            Raw  : Frame_Bits;
            Last : Natural;
            Same : Boolean;
         begin
            Unstuffed (F, Raw, Last);
            Same := D.Remote = F.Remote and then D.DLC = F.Length
              and then D.Count = (if F.Remote then 0 else F.Length)
              and then D.CRC_Seen = Natural (CRC (Raw (1 .. Last - 15)))
              and then (for all J in 0 .. D.Count - 1 =>
                          D.Data (J) = F.Data (J))
              and then
                (case F.Id.Kind is
                    when Standard_Format =>
                      D.Full < 0 and then D.Id = Natural (F.Id.Base),
                    when Extended_Format =>
                      D.Full = Natural (F.Id.Full));
            Check ("sigrok reads frame" & I'Image & " as sent: "
                   & (case F.Id.Kind is
                         when Standard_Format =>
                           "std " & Hex (Unsigned_32 (F.Id.Base), 3),
                         when Extended_Format =>
                           "ext " & Hex (Unsigned_32 (F.Id.Full), 8))
                   & (if F.Remote then " remote" else "")
                   & ", CRC " & Hex (Unsigned_32 (D.CRC_Seen), 4),
                   Same);
         end;
      end loop;
   end Sigrok;

   --------------
   -- Elements --
   --------------

   procedure FDCAN_Elements is
      use Keel.Bus.CAN.Elements;
      F : constant Frame :=
        (Id => Std (16#123#), Length => 3,
         Data => [16#11#, 16#22#, 16#33#, others => 0], others => <>);
      E : constant Element := To_Tx (F);
      G : constant Frame :=
        (Id => Ext (16#1ABC_DEF#), Remote => True, Length => 4,
         others => <>);
   begin
      Check ("Tx element for std 123h, 3 bytes: 048C0000h 00030000h"
             & " 00332211h", E = [16#048C_0000#, 16#0003_0000#,
                                 16#0033_2211#, 0]);
      Check ("an element back to the same frame", From_Rx (E) = F);
      Check ("ext remote 1ABCDEFh: XTD and RTR set, data dropped",
             To_Tx (G) (0) = 16#61AB_CDEF#
             and then From_Rx (To_Tx (G)) = G);
      Check ("a classic DLC of 12 reads as 8 bytes",
             From_Rx ([16#048C_0000#, 16#000C_0000#, 1, 2]).Length = 8);
   end FDCAN_Elements;

   -----------------
   -- Confinement --
   -----------------

   procedure Confinement_Rules is
      C : Conf.Counters := (0, 0);
   begin
      for I in 1 .. 16 loop
         Conf.Apply (C, Conf.Unacknowledged);
      end loop;
      Check ("16 unacknowledged frames: TEC 128, error passive",
             C.TEC = 128 and then Conf.State (C) = Error_Passive);
      for I in 1 .. 1_000 loop
         Conf.Apply (C, Conf.Unacknowledged);
      end loop;
      Check ("1000 more: TEC still 128, never bus off", C.TEC = 128);
      C := (0, 0);
      for I in 1 .. 32 loop
         Conf.Apply (C, Conf.Transmit_Error);
      end loop;
      Check ("32 transmit errors from 0: TEC 256, bus off",
             C.TEC = 256 and then Conf.State (C) = Bus_Off);
      Conf.Apply (C, Conf.Recovered);
      Check ("recovered: both counts 0", C = (0, 0));
      C := (0, 130);
      Conf.Apply (C, Conf.Received);
      Check ("a good frame at REC 130: REC 127, active again",
             C.REC = 127 and then Conf.State (C) = Error_Active);
   end Confinement_Rules;

   -------------------
   -- The MCP2515 --
   -------------------

   type Chip_Array is array (Models.Chip_Index) of Chip.Chip;
   Chips : Chip_Array;
   D1    : Models.Device (1);
   D2    : Models.Device (2);

   procedure Driver is
      Stat : Keel.Status;
      S    : Status;
      F    : Frame;
      Got  : Boolean;
      H    : Health;
      Sent : constant Frame :=
        (Id => Std (16#123#), Length => 3,
         Data => [16#11#, 16#22#, 16#33#, others => 0], others => <>);
      Ask  : constant Frame :=
        (Id => Std (16#124#), Remote => True, Length => 4, others => <>);
      Long : constant Frame :=
        (Id => Ext (16#1ABC_DEF#), Length => 8,
         Data => [1, 2, 3, 4, 5, 6, 7, 8], others => <>);
      Rest : Chip.Chip;
   begin
      Models.Remove (1);
      Chip.Start (Rest, D1, 8_000_000, 125_000, Normal, Stat);
      Check ("no chip: Start says Timeout", Stat = Keel.Timeout);

      Models.Power_On (1);
      Chip.Start (Chips (1), D1, 8_000_000, 125_000, Loopback, Stat);
      Check ("Start at 125k from 8 MHz, loopback",
             Stat = Keel.Ok and then Chip.Started (Chips (1)));
      Check ("CNF1 to CNF3 are 41h, BCh, 01h; CANINTE 03h",
             Models.Register (1, 16#2A#) = 16#41#
             and then Models.Register (1, 16#29#) = 16#BC#
             and then Models.Register (1, 16#28#) = 16#01#
             and then Models.Register (1, 16#2B#) = 16#03#);
      Check ("RXB0CTRL 64h (any frame, rollover), RXB1CTRL 60h",
             Models.Register (1, 16#60#) = 16#64#
             and then Models.Register (1, 16#70#) = 16#60#);
      Check ("CANSTAT shows Loopback",
             (Models.Register (1, 16#0E#) and 16#E0#) = 16#40#);

      for Fr of Frame_List'[Sent, Ask, Long] loop
         Chip.Send (Chips (1), D1, Fr, S);
         Models.Step;
         Chip.Receive (Chips (1), D1, F, Got);
         Check ("loopback: " & (if Fr.Remote then "remote" else "data")
                & (if Fr.Id.Kind = Standard_Format then " std"
                   else " ext")
                & " frame comes back whole",
                S = Ok and then Got and then F = Fr);
      end loop;
      Chip.Receive (Chips (1), D1, F, Got);
      Check ("nothing more waiting", not Got);

      for I in 1 .. 3 loop
         Chip.Send (Chips (1), D1, Sent, S);
      end loop;
      Chip.Send (Chips (1), D1, Sent, S);
      Check ("three buffers loaded, the fourth send is Full", S = Full);
      for I in 1 .. 3 loop
         Models.Step;
      end loop;
      for I in 1 .. 3 loop
         Chip.Receive (Chips (1), D1, F, Got);
      end loop;
      Chip.Check (Chips (1), D1, H);
      Check ("after three: one more lost to a full RXB0 and RXB1",
             Chip.Overruns (Chips (1)) = 1 and then H.State = Error_Active);
      declare
         Before : constant Natural := Models.SPI_Bytes (1);
         Middle : Natural;
      begin
         Chip.Send (Chips (1), D1, Long, S);
         Middle := Models.SPI_Bytes (1);
         Models.Step;
         Chip.Receive (Chips (1), D1, F, Got);
         Put_Line ("  SPI bytes: a send" & Natural'Image (Middle - Before)
                   & ", a receive"
                   & Natural'Image (Models.SPI_Bytes (1) - Middle));
         Check ("a receive is READ STATUS and READ RX BUFFER, 16 bytes",
                Got and then Models.SPI_Bytes (1) - Middle = 16);
      end;
   end Driver;

   --  The telemetry bus's frames: there and back, the absent values,
   --  what counts as telemetry, and who wins arbitration
   procedure Frames is
      use Telemetry;
      A : constant Sensors :=
        (Centi_C => 2_134, Centi_RH => 4_567, Pascals => 101_325,
         From => BME280, Sequence => 5);
      B : constant Sensors :=
        (Centi_C => -1_050, From => SHT40, Sequence => 15,
         others => <>);
      None_At_All : constant Sensors := (others => <>);
      H : constant Heartbeat :=
        (State => Error_Passive, TEC => 128, REC => 3,
         Uptime_Ms => 123_456_789, Sequence => 200);
      F : constant Frame := Sensor_Frame (2, A);
      Line : String (1 .. 24);
      Hex_Digits : constant String := "0123456789abcdef";
   begin
      for I in 0 .. 7 loop
         Line (3 * I + 1 .. 3 * I + 3) :=
           " " & Hex_Digits (Natural (F.Data (I)) / 16 + 1)
           & Hex_Digits (Natural (F.Data (I)) mod 16 + 1);
      end loop;
      Put_Line ("  node 2's sensors, 21.34 C, 45.67 %RH, 101325 Pa:");
      Put_Line ("  102 [8]" & Line);
      Check ("sensors there and back, as sent",
             Kind_Of (F) = Sensor_Kind and then Node_Of (F) = 2
             and then To_Sensors (F) = A);
      Check ("-10.50 C from an SHT40, no humidity or pressure",
             To_Sensors (Sensor_Frame (15, B)) = B);
      Check ("no sensor at all: every field Absent",
             To_Sensors (Sensor_Frame (1, None_At_All)) = None_At_All);
      Check ("heartbeat there and back: passive, TEC 128, 34 hours up",
             Kind_Of (Heartbeat_Frame (1, H)) = Heartbeat_Kind
             and then To_Heartbeat (Heartbeat_Frame (1, H)) = H);
      Check ("not telemetry: 100h, 710h, remote, extended, short",
             Kind_Of ((Id => Std (16#100#), Length => 8, others => <>))
               = Other_Kind
             and then Kind_Of ((Id => Std (16#710#), Length => 8,
                                others => <>)) = Other_Kind
             and then Kind_Of ((Id => Std (16#102#), Remote => True,
                                Length => 8, others => <>)) = Other_Kind
             and then Kind_Of ((Id => Ext (16#102#), Length => 8,
                                others => <>)) = Other_Kind
             and then Kind_Of ((Id => Std (16#102#), Length => 7,
                                others => <>)) = Other_Kind);
      Check ("node 15's sensors beat node 1's heartbeat",
             Wins (Sensor_Frame (15, A), Heartbeat_Frame (1, H)));
   end Frames;

   procedure Two_Nodes is
      Stat : Keel.Status;
      S    : Status;
      F    : Frame;
      Got  : Boolean;
      H    : Health;
      Beat : constant Frame :=
        Telemetry.Heartbeat_Frame (1, (Uptime_Ms => 1_000, others => <>));
      Ok_All : Boolean := True;
      TEC_Seen : array (1 .. 40) of Natural := [others => 0];
   begin
      Models.Power_On (1, 8_000_000);
      Models.Power_On (2, 16_000_000);
      Models.Connect (True);
      Chip.Start (Chips (1), D1, 8_000_000, 125_000, Normal, Stat);
      Chip.Start (Chips (2), D2, 16_000_000, 125_000, Normal, Stat);
      Check ("two nodes: 8 MHz and 16 MHz crystals, 125k both",
             Stat = Keel.Ok);
      Check ("CNF1 differs, BRP 1 at 8 MHz and 3 at 16 MHz; the rate"
             & " is the same", Models.Register (1, 16#2A#) = 16#41#
             and then Models.Register (2, 16#2A#) = 16#43#
             and then Models.Bit_Rate_Of (1) = 125_000
             and then Models.Bit_Rate_Of (2) = 125_000);
      for I in 1 .. 10 loop
         Chip.Send (Chips (1), D1, Beat, S);
         Models.Step;
         Chip.Receive (Chips (2), D2, F, Got);
         Ok_All := Ok_All and then S = Ok and then Got and then F = Beat;
      end loop;
      Check ("ten heartbeats from node 1 reach node 2", Ok_All);
      Chip.Check (Chips (1), D1, H);
      Check ("both counters 0", H.TEC = 0 and then H.REC = 0);

      --  Node 2 unplugged: node 1 alone, its frames unacknowledged
      Models.Connect (False);
      Chip.Send (Chips (1), D1, Beat, S);
      for I in TEC_Seen'Range loop
         Models.Step;
         Chip.Check (Chips (1), D1, H);
         TEC_Seen (I) := H.TEC;
      end loop;
      Put_Line ("  alone, TEC after each retry:");
      Put ("  ");
      for I in 1 .. 20 loop
         Put (Img (TEC_Seen (I)) & (if I = 20 then "" else " "));
      end loop;
      New_Line;
      Check ("alone: TEC climbs 8 a retry to 128 and stays",
             TEC_Seen (1) = 8 and then TEC_Seen (16) = 128
             and then TEC_Seen (40) = 128 and then H.State = Error_Passive);
      --  Plugged back: the frame goes, and the counts come down
      Models.Connect (True);
      Models.Step;
      Chip.Receive (Chips (2), D2, F, Got);
      Chip.Check (Chips (1), D1, H);
      Check ("back on the bus: the frame arrives, TEC 127, active",
             Got and then H.TEC = 127 and then H.State = Error_Active);
      for I in 1 .. 127 loop
         Chip.Send (Chips (1), D1, Beat, S);
         Models.Step;
         Chip.Receive (Chips (2), D2, F, Got);
      end loop;
      Chip.Check (Chips (1), D1, H);
      Check ("127 good frames later, TEC 0", H.TEC = 0);

      --  Node 2 at the wrong rate: every frame of node 1's is an error
      Chip.Start (Chips (2), D2, 16_000_000, 250_000, Normal, Stat);
      declare
         Tries : Natural := 0;
      begin
         Chip.Send (Chips (1), D1, Beat, S);
         loop
            Models.Step;
            Tries := Tries + 1;
            Chip.Check (Chips (1), D1, H);
            exit when H.State = Bus_Off or else Tries = 100;
         end loop;
         Check ("node 2 at 250k: node 1 bus off after" & Tries'Image
                & " tries", H.State = Bus_Off and then Tries = 32);
         Chip.Send (Chips (1), D1, Beat, S);
         Check ("bus off: Send says Off_Bus", S = Off_Bus);
         Chip.Check (Chips (2), D2, H);
         Check ("node 2's REC is 32, one a frame", H.REC = 32);
         for I in 1 .. Models.Recovery_Steps loop
            Models.Step;
         end loop;
         Chip.Check (Chips (1), D1, H);
         Check ("after 128 x 11 recessive bits: active, TEC 0",
                H.State = Error_Active and then H.TEC = 0);
      end;
   end Two_Nodes;
begin
   Timing;
   Arbitration;
   Frame_Bits_Test;
   Sigrok;
   FDCAN_Elements;
   Confinement_Rules;
   Driver;
   Frames;
   Two_Nodes;
   if Failures = 0 then
      Put_Line ("can_host: all passed");
   else
      Put_Line ("can_host:" & Failures'Image & " FAILED");
      raise Program_Error;
   end if;
end CAN_Host;
