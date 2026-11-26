--  SPDX-License-Identifier: Apache-2.0
--  Keel.USB.Device.CDC_ACM.Serial: the serial port. Two rings, one
--  each way; Write and Read are the console a shell or a log uses,
--  and the four class procedures plug into Keel.USB.Device.Stack.
--  Poll moves bytes between the rings and the bulk endpoints.
generic
   with package Port is new Keel.USB.Controller_Signature (<>);
   --  The two bulk endpoints of the data interface. The interrupt
   --  endpoint for notifications is in the configuration, since
   --  CDC asks for one, but Keel sends none on it.
   Data_Out  : Endpoint_Number;
   Data_In   : Endpoint_Number;
   --  2**Ring_Bits bytes in each ring
   Ring_Bits : Positive := 10;
   --  Called while Write waits for room: the program's Poll of the
   --  stack and of this port
   with procedure Wait;
package Keel.USB.Device.CDC_ACM.Serial is
   --  The class procedures, for the stack
   procedure Setup
     (C      : in out Port.Controller;
      S      : Setup_Packet;
      Act    : out Class_Action;
      Reply  : out Reply_Bytes;
      Length : out Natural);
   procedure Data
     (C : in out Port.Controller; S : Setup_Packet; D : Byte_Array);
   procedure Configured (C : in out Port.Controller; On : Boolean);
   procedure Endpoint_Event (C : in out Port.Controller; E : Event);

   --  Sends what is waiting, and lets the host send again when there
   --  is room. Call it from the main loop, after the stack's Poll.
   procedure Poll (C : in out Port.Controller);

   --  The console. While a terminal has the port open (DTR set),
   --  Write waits for room, calling Wait; with no terminal, it
   --  keeps what fits and counts the rest as dropped, so a program
   --  never hangs on a port nobody reads.
   procedure Write (Text : String);
   procedure Read (Ch : out Character; Got : out Boolean);
   function Space return Natural;

   function Coding return Line_Coding;
   function Lines return Line_State;
   function Is_Open return Boolean;

   type Counts is record
      Received : Natural := 0;
      Sent     : Natural := 0;
      Dropped  : Natural := 0;
      Packets  : Natural := 0;
   end record;

   function Statistics return Counts;
end Keel.USB.Device.CDC_ACM.Serial;
