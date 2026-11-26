--  SPDX-License-Identifier: Apache-2.0
--  A node on the telemetry bus. Poll moves it on one step each time
--  round the main loop: it takes the frames waiting, keeps the last
--  of each from every other node, checks the controller's counters
--  every 100 ms and logs each change of error state, restarts the
--  controller from bus-off where it must, and sends its own
--  heartbeat every second and its sensors every two.
with Keel.Bus.CAN;  use Keel.Bus.CAN;
with Telemetry;     use Telemetry;

package Node is
   Heartbeat_Ms : constant := 1_000;
   Sensor_Ms    : constant := 2_000;
   Check_Ms     : constant := 100;
   --  A peer not heard from for this long is shown as silent
   Silent_Ms    : constant := 3_000;

   procedure Poll;

   function Number return Node_Number;
   procedure Set_Number (N : Node_Number);

   --  Telemetry on or off; the node still receives and checks
   procedure Set_Sending (On : Boolean);
   function Sending return Boolean;

   --  Print every frame received, as "rx 102 [8] 2c 09 ..."
   procedure Set_Watching (On : Boolean);

   --  The counters at the last check
   function Last_Health return Health;

   type Peer is record
      Heard     : Boolean   := False;
      Heard_Ms  : Natural   := 0;   --  uptime ms of the last frame
      Air       : Sensors;
      Has_Air   : Boolean   := False;
      Beat      : Heartbeat;
      Has_Beat  : Boolean   := False;
      Frames    : Natural   := 0;
      Missed    : Natural   := 0;   --  gaps in the sequence numbers
   end record;

   function Peer_Of (N : Node_Number) return Peer;

   --  Frames that were neither telemetry nor from another node,
   --  sends refused (Full or Off_Bus), and state changes
   function Unrelated return Natural;
   function Refused return Natural;
   function Changes return Natural;

   --  Forget the peers and the counts, after a restart at a new rate
   procedure Reset;
end Node;
