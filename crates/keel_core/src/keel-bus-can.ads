--  SPDX-License-Identifier: Apache-2.0
--  Keel.Bus.CAN: the Controller Area Network, the portable part.
--  Identifiers as two types, frames and how they arbitrate, the
--  error states, the bit timing with a proved solver for each
--  controller's limits, and the signature a node is written
--  against. Keel.Bus.CAN.Bits lays out a frame's bits as they cross
--  the bus, Keel.Bus.CAN.Confinement models the error counters, and
--  Keel.Bus.CAN.Elements packs the FDCAN's message RAM. The
--  controllers are Keel.Drivers.MCP2515, on SPI, and
--  Keel.Bus.CAN.STM32G4, the STM32G474's FDCAN1.
with Interfaces;

package Keel.Bus.CAN
  with Pure, SPARK_Mode
is
   use type Interfaces.Unsigned_8;
   subtype Byte is Interfaces.Unsigned_8;

   --  The two identifier formats (CAN 2.0, Part B, 3.2.1): 11 bits
   --  in a standard frame, 29 in an extended one. Two types, so a
   --  number meant as one can't be passed as the other.
   type Standard_Id is range 0 .. 2**11 - 1;
   type Extended_Id is range 0 .. 2**29 - 1;

   type Format is (Standard_Format, Extended_Format);

   type Identifier (Kind : Format := Standard_Format) is record
      case Kind is
         when Standard_Format => Base : Standard_Id := 0;
         when Extended_Format => Full : Extended_Id := 0;
      end case;
   end record;

   function Std (N : Standard_Id) return Identifier is
     ((Kind => Standard_Format, Base => N));
   function Ext (N : Extended_Id) return Identifier is
     ((Kind => Extended_Format, Full => N));

   --  The seven most significant identifier bits must not all be
   --  recessive (Part A, 3.1.1; Part B, 3.2.1): 7F0h and up in a
   --  standard frame, 1FC00000h and up in an extended one. Keel
   --  sends only identifiers that pass, and receives any.
   function Sendable (Id : Identifier) return Boolean is
     (case Id.Kind is
         when Standard_Format => Id.Base < 16#7F0#,
         when Extended_Format => Id.Full < 16#1FC0_0000#);

   --  A frame. A remote frame asks for the data frame with its
   --  identifier: it has a length, but no data.
   subtype Data_Length is Natural range 0 .. 8;
   type Payload is array (0 .. 7) of Byte;

   type Frame is record
      Id     : Identifier;
      Remote : Boolean     := False;
      Length : Data_Length := 0;
      Data   : Payload     := [others => 0];
   end record;

   --  Data past Length is 0, and a remote frame's is all 0: the form
   --  a frame has when it comes off the bus
   function Clean (F : Frame) return Boolean is
     (for all I in Payload'Range =>
        (if F.Remote or else I >= F.Length then F.Data (I) = 0));

   --  Arbitration. The arbitration field goes out most significant
   --  bit first; 0 is dominant, and a node that sends a recessive
   --  bit and reads back a dominant one stops sending. So the frame
   --  whose field is the smaller number wins, and its bits arrive
   --  undamaged. Key is that number: the base identifier, then RTR
   --  (SRR in an extended frame), IDE, and in an extended frame the
   --  18 low identifier bits and RTR.
   type Key_Value is range 0 .. 2**32 - 1;

   function Key (Id : Identifier; Remote : Boolean) return Key_Value is
     (case Id.Kind is
         when Standard_Format =>
           Key_Value (Id.Base) * 2**21 + (if Remote then 2**20 else 0),
         when Extended_Format =>
           Key_Value (Id.Full / 2**18) * 2**21 + 2**20 + 2**19
           + Key_Value (Id.Full mod 2**18) * 2
           + (if Remote then 1 else 0));

   function Wins (A, B : Frame) return Boolean is
     (Key (A.Id, A.Remote) < Key (B.Id, B.Remote));

   --  What follows from Key, proved. A standard frame beats an
   --  extended one with the same base identifier; a data frame beats
   --  a remote one with the same identifier; among standard frames
   --  the lower identifier wins; and two frames tie only if their
   --  identifiers and RTR bits are the same.
   procedure Standard_First
     (S : Standard_Id; E : Extended_Id; R1, R2 : Boolean)
     with Ghost, Global => null,
          Pre  => Standard_Id (E / 2**18) = S,
          Post => Key (Std (S), R1) < Key (Ext (E), R2);

   procedure Data_First (Id : Identifier)
     with Ghost, Global => null,
          Post => Key (Id, False) < Key (Id, True);

   procedure Lower_First (A, B : Standard_Id; R1, R2 : Boolean)
     with Ghost, Global => null,
          Pre  => A < B,
          Post => Key (Std (A), R1) < Key (Std (B), R2);

   procedure One_Winner (A, B : Identifier; R1, R2 : Boolean)
     with Ghost, Global => null,
          Pre  => Key (A, R1) = Key (B, R2),
          Post => A = B and then R1 = R2;

   --  Fault confinement (Part B, 8). Every node counts its transmit
   --  and receive errors: from 128 on either it is error passive and
   --  sends only recessive error flags (rule 9); a transmit count of
   --  256 takes it off the bus (rule 10). The counts are "heavily
   --  disturbed" above about 96 (the note to rule 12).
   type Error_State is (Error_Active, Error_Passive, Bus_Off);

   Passive_Level : constant := 128;
   Off_Level     : constant := 256;
   Warning_Level : constant := 96;

   function State_Of (TEC, REC : Natural) return Error_State is
     (if TEC >= Off_Level then Bus_Off
      elsif TEC >= Passive_Level or else REC >= Passive_Level
      then Error_Passive
      else Error_Active);

   --  What a controller reports. Its registers hold a TEC of 0 to
   --  255, so bus-off comes from a flag of its own (the MCP2515's
   --  EFLG.TXBO, the FDCAN's PSR.BO), and State is the controller's.
   subtype Count_8 is Natural range 0 .. 255;
   type Health is record
      State   : Error_State := Error_Active;
      TEC     : Count_8     := 0;
      REC     : Count_8     := 0;
      Warning : Boolean     := False;
   end record;

   --  Bit timing (Part B, 10). A bit is a whole number of time
   --  quanta, each Prescaler cycles of the controller's clock: one
   --  for SYNC_SEG, then PROP_SEG and PHASE_SEG1, then the sample
   --  point, then PHASE_SEG2. Resynchronizing lengthens PHASE_SEG1
   --  or shortens PHASE_SEG2 by up to SJW quanta. A controller with
   --  one field for the time before the sample point has Prop 0 and
   --  that whole time in Phase1.
   type Bit_Timing is record
      Prescaler : Positive range 1 .. 1_024 := 1;
      Prop      : Natural range 0 .. 8     := 0;
      Phase1    : Positive range 1 .. 256  := 1;
      Phase2    : Positive range 1 .. 128  := 1;
      SJW       : Positive range 1 .. 128  := 1;
   end record;

   function Quanta (T : Bit_Timing) return Positive is
     (1 + T.Prop + T.Phase1 + T.Phase2);

   --  The sample point, in thousandths of the bit
   subtype Per_Mille is Natural range 0 .. 1_000;
   function Sample_Point (T : Bit_Timing) return Per_Mille is
     ((1 + T.Prop + T.Phase1) * 1_000 / Quanta (T));

   subtype Clock_Hz is Positive range 1_000_000 .. 500_000_000;
   subtype Bit_Rate is Positive range 10_000 .. 1_000_000;

   --  T makes exactly Rate from Clock
   function Exact (Clock : Clock_Hz; Rate : Bit_Rate; T : Bit_Timing)
     return Boolean
   is (Long_Long_Integer (T.Prescaler) * Long_Long_Integer (Quanta (T))
       * Long_Long_Integer (Rate) = Long_Long_Integer (Clock));

   --  What a controller's bit-timing registers can hold. Step 2:
   --  even prescalers only. Split: PROP_SEG and PHASE_SEG1 are
   --  fields of their own, each 1 to Segment_Max. Before_Max: the
   --  most quanta between SYNC_SEG and the sample point.
   type Timing_Limits is record
      Prescaler_Min  : Positive range 1 .. 1_024;
      Prescaler_Max  : Positive range 1 .. 1_024;
      Prescaler_Step : Positive range 1 .. 2;
      Split          : Boolean;
      Segment_Max    : Positive range 1 .. 8;
      Before_Max     : Positive range 2 .. 256;
      Phase2_Min     : Positive range 1 .. 128;
      Phase2_Max     : Positive range 1 .. 128;
      SJW_Max        : Positive range 1 .. 128;
      Quanta_Min     : Positive range 4 .. 400;
      Quanta_Max     : Positive range 4 .. 400;
   end record;

   --  T fits L, and keeps the rules every controller shares: the
   --  time before the sample point at least PHASE_SEG2, and SJW no
   --  longer than either phase segment (Part B, 10; MCP2515 data
   --  sheet, 5.5)
   function Valid (L : Timing_Limits; T : Bit_Timing) return Boolean is
     (T.Prescaler in L.Prescaler_Min .. L.Prescaler_Max
      and then T.Prescaler mod L.Prescaler_Step = 0
      and then (if L.Split
                then T.Prop in 1 .. L.Segment_Max
                     and then T.Phase1 <= L.Segment_Max
                else T.Prop = 0)
      and then T.Prop + T.Phase1 <= L.Before_Max
      and then T.Phase2 in L.Phase2_Min .. L.Phase2_Max
      and then T.Prop + T.Phase1 >= T.Phase2
      and then T.SJW <= L.SJW_Max
      and then T.SJW <= T.Phase1
      and then T.SJW <= T.Phase2
      and then Quanta (T) in L.Quanta_Min .. L.Quanta_Max);

   --  MCP2515 (DS20001801K, 5.3 to 5.5): TQ is 2 x (BRP + 1) cycles
   --  of the oscillator, BRP 0 to 63; PropSeg and PS1 1 to 8 quanta,
   --  PS2 2 to 8, SJW 1 to 4
   MCP2515_Limits : constant Timing_Limits :=
     (Prescaler_Min => 2, Prescaler_Max => 128, Prescaler_Step => 2,
      Split => True, Segment_Max => 8, Before_Max => 16,
      Phase2_Min => 2, Phase2_Max => 8, SJW_Max => 4,
      Quanta_Min => 5, Quanta_Max => 25);

   --  FDCAN nominal timing (RM0440 Rev 9, 44.4.7): NBRP 0 to 511,
   --  NTSEG1 0 to 255, NTSEG2 0 to 127, NSJW 0 to 127, each one
   --  less than it gives; and a bit of 4 to 81 quanta
   FDCAN_Limits : constant Timing_Limits :=
     (Prescaler_Min => 1, Prescaler_Max => 512, Prescaler_Step => 1,
      Split => False, Segment_Max => 1, Before_Max => 256,
      Phase2_Min => 1, Phase2_Max => 128, SJW_Max => 128,
      Quanta_Min => 4, Quanta_Max => 81);

   --  CiA's recommendation for the sample point: as close as
   --  possible to 87.5 percent
   Recommended_Sample_Point : constant Per_Mille := 875;

   --  The timing for exactly Rate from Clock: of the prescalers that
   --  give a whole number of quanta L allows, the one whose sample
   --  point comes closest to Target, the smallest on a tie; SJW as
   --  long as the rules let it be. Found is False if no prescaler
   --  gives an exact rate.
   procedure Solve
     (L      : Timing_Limits;
      Clock  : Clock_Hz;
      Rate   : Bit_Rate;
      Target : Per_Mille;
      T      : out Bit_Timing;
      Found  : out Boolean)
     with Post => (if Found then Valid (L, T)
                                 and then Exact (Clock, Rate, T));

   --  How a controller listens.
   --  Normal: it sends, receives and acknowledges.
   --  Listen_Only: it receives, and sends nothing, not even an ACK.
   --  Loopback: its frames come straight back to it and never reach
   --  the bus; the self-test.
   type Mode is (Normal, Listen_Only, Loopback);

   --  What a send can come back with.
   --  Full: every transmit buffer is waiting; try again later.
   --  Off_Bus: the controller is bus off and sends nothing.
   --  No_Controller: it didn't answer, or isn't started.
   type Status is (Ok, Full, Off_Bus, No_Controller);

   --  What a node needs from a controller. Send queues F and returns;
   --  the controller retries it until it goes or the controller
   --  leaves the bus. Receive takes the oldest frame waiting, if
   --  there is one. Check reads the counters and the state. Restart
   --  starts the recovery from bus-off where the controller doesn't
   --  start it by itself.
   generic
      type Controller (<>) is limited private;
      with procedure Send
        (C : in out Controller; F : Frame; Stat : out Status);
      with procedure Receive
        (C : in out Controller; F : out Frame; Got : out Boolean);
      with procedure Check (C : in out Controller; H : out Health);
      with procedure Restart (C : in out Controller);
   package Controller_Signature is
      pragma Warnings (Off, Send);
      pragma Warnings (Off, Receive);
      pragma Warnings (Off, Check);
      pragma Warnings (Off, Restart);
   end Controller_Signature;
end Keel.Bus.CAN;
