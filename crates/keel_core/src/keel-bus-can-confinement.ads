--  SPDX-License-Identifier: Apache-2.0
--  Keel.Bus.CAN.Confinement: the error counters of CAN 2.0, Part B,
--  section 8, as a model. Every controller counts in hardware; this
--  is what the host tests and the proofs reason with, to say what a
--  node's counters should do before the board shows what they do.
package Keel.Bus.CAN.Confinement
  with Pure, SPARK_Mode
is
   --  The counts. The transmit count stops at 256, bus-off; Keel
   --  keeps the receive count to 255, as the MCP2515's REC register
   --  does.
   type Counters is record
      TEC : Natural range 0 .. Off_Level := 0;
      REC : Count_8                      := 0;
   end record;

   function State (C : Counters) return Error_State is
     (State_Of (C.TEC, C.REC));

   --  What can happen to a node, and the rules they come under.
   --  Sent: a frame went and was acknowledged (rule 7).
   --  Received: a frame came in whole and was acknowledged (rule 8).
   --  Transmit_Error: an error while sending, so an error flag
   --    (rule 3).
   --  Unacknowledged: an ACK error while sending, and no dominant
   --    bit during the error flag: nobody else is on the bus (rule
   --    3 with exception 1).
   --  Receive_Error: an error while receiving (rule 1).
   --  Dominant_After_Flag: a dominant bit first after the node's own
   --    error flag while receiving (rule 2).
   --  Recovered: 128 times 11 recessive bits while bus off (rule 12).
   type Event is
     (Sent, Received, Transmit_Error, Unacknowledged, Receive_Error,
      Dominant_After_Flag, Recovered);

   --  Rule 8 leaves a receive count above 127 anywhere from 119 to
   --  127 after a good frame; the model takes 127
   After_Passive_Receive : constant := 127;

   --  The rules. A node that is bus off only counts the recessive
   --  bits until it may come back.
   procedure Apply (C : in out Counters; E : Event)
     with Post =>
       (if State (C'Old) = Bus_Off then
          (if E = Recovered then C = (0, 0) else C = C'Old)
        else
          (case E is
              when Sent =>
                C.TEC = Natural'Max (C'Old.TEC - 1, 0)
                and then C.REC = C'Old.REC,
              when Received =>
                C.TEC = C'Old.TEC
                and then C.REC =
                  (if C'Old.REC = 0 then 0
                   elsif C'Old.REC <= 127 then C'Old.REC - 1
                   else After_Passive_Receive),
              when Transmit_Error =>
                C.TEC = Natural'Min (C'Old.TEC + 8, Off_Level)
                and then C.REC = C'Old.REC,
              when Unacknowledged =>
                C.TEC =
                  (if State (C'Old) = Error_Passive then C'Old.TEC
                   else C'Old.TEC + 8)
                and then C.REC = C'Old.REC,
              when Receive_Error =>
                C.TEC = C'Old.TEC
                and then C.REC = Natural'Min (C'Old.REC + 1, 255),
              when Dominant_After_Flag =>
                C.TEC = C'Old.TEC
                and then C.REC = Natural'Min (C'Old.REC + 8, 255),
              when Recovered =>
                C = C'Old));

   --  The note at the end of section 8: a node alone on the bus
   --  "can become error passive but not bus off". Proved here: from
   --  any transmit count up to 135, unacknowledged frames leave it
   --  at 135 or less, never bus off.
   procedure Alone (C : in out Counters)
     with Ghost,
          Pre  => C.TEC <= 135,
          Post => C.TEC <= 135 and then State (C) /= Bus_Off;
end Keel.Bus.CAN.Confinement;
