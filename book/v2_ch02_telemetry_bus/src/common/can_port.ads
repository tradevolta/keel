--  SPDX-License-Identifier: Apache-2.0
--  The board's CAN controller, as the node wants it. The body is the
--  board's: an MCP2515 on SPI0 on the Pico, FDCAN1 on the NUCLEO.
--  There is one controller, so Handle carries nothing and Port is
--  the only one; Signature is Keel.Bus.CAN's controller signature.
with Keel;
with Keel.Bus.CAN;  use Keel.Bus.CAN;

package Can_Port is
   type Handle is limited null record;
   Port : Handle;

   --  Start the controller at Rate, in Run mode; again after Close
   --  for another rate or mode
   procedure Open
     (Rate : Bit_Rate; Run : Mode; Result : out Keel.Status);
   procedure Close
     with Pre => Is_Open, Post => not Is_Open;
   function Is_Open return Boolean;

   function Rate return Bit_Rate
     with Pre => Is_Open;
   function Running return Mode
     with Pre => Is_Open;
   function Timing return Bit_Timing
     with Pre => Is_Open;

   --  The controller's clock: the MCP2515's crystal, the FDCAN's
   --  kernel clock. Not_Supported where it is fixed.
   function Clock return Clock_Hz;
   procedure Set_Clock (Hz : Clock_Hz; Result : out Keel.Status)
     with Pre => not Is_Open;

   procedure Send (C : in out Handle; F : Frame; Stat : out Status)
     with Pre => Is_Open and then Sendable (F.Id);
   procedure Receive
     (C : in out Handle; F : out Frame; Got : out Boolean)
     with Pre => Is_Open;
   procedure Check (C : in out Handle; H : out Health)
     with Pre => Is_Open;
   procedure Restart (C : in out Handle)
     with Pre => Is_Open;

   package Signature is new Controller_Signature
     (Handle, Send, Receive, Check, Restart);

   --  A frame may be waiting: the MCP2515's INT pin is low. Always
   --  True where reading the controller costs nothing.
   function Waiting return Boolean;

   --  This board's node number unless "can node" changes it
   function Default_Node return Positive;

   --  "MCP2515 on SPI0 ..., 8 MHz crystal"
   function Name return String;
   --  Frames sent and received, frames lost to a full receive FIFO,
   --  restarts from bus-off; and the last protocol error, if the
   --  controller keeps one
   function Counts return String;
end Can_Port;
