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
