--  SPDX-License-Identifier: Apache-2.0
--  Keel.USB.Device.Stack: one device on one controller. Poll takes
--  the controller's events and runs endpoint 0's control transfers:
--  Keel.USB.Device.Decide answers the standard requests, the
--  descriptors come from Device, Config and Strings, and the rest
--  goes to the classes through the four procedures below. Never
--  waits, so the main loop calls Poll beside its other work.
with Keel.USB.Descriptors;

generic
   with package Port is new Keel.USB.Controller_Signature (<>);
   Device  : Keel.USB.Descriptors.Device_Descriptor;
   Config  : Keel.USB.Descriptors.Item_List;
   Strings : String;
   --  A request for an interface, or a class or vendor request
   with procedure Class_Setup
     (C      : in out Port.Controller;
      S      : Setup_Packet;
      Act    : out Class_Action;
      Reply  : out Reply_Bytes;
      Length : out Natural);
   --  The data of a request Class_Setup said to expect
   with procedure Class_Data
     (C : in out Port.Controller; S : Setup_Packet; Data : Byte_Array);
   --  The configuration changed: 0 is none. Classes arm their
   --  endpoints here; the stack has opened them.
   with procedure Configured (C : in out Port.Controller; Value : Byte);
   --  Sent and Received on endpoints other than 0
   with procedure Endpoint_Event
     (C : in out Port.Controller; E : Event);
package Keel.USB.Device.Stack is
   --  Pull D+ up: the host sees a device arrive. Not_Supported:
   --  Config isn't Well_Formed, and the device stays away.
   procedure Start (C : in out Port.Controller; Stat : out Status);

   --  Everything the controller has to report, up to 16 events
   procedure Poll (C : in out Port.Controller);

   function State return Device_State;
   function Configuration return Byte;
   function Address return Device_Address;
   function Suspended return Boolean;

   --  Counts since Start, each stopping at Natural'Last
   type Counts is record
      Resets   : Natural := 0;
      Setups   : Natural := 0;
      Stalls   : Natural := 0;
      Suspends : Natural := 0;
   end record;

   function Statistics return Counts;

   --  The last requests, for the shell: the eight bytes, and how
   --  many bytes the data stage carried, or that it was stalled
   type Record_Entry is record
      Packet  : Setup_Bytes := [others => 0];
      Stalled : Boolean     := False;
      Bytes   : Natural     := 0;
   end record;

   History_Size : constant := 32;
   type History_List is array (1 .. History_Size) of Record_Entry;

   --  Oldest first; Last entries are filled
   procedure Recent (H : out History_List; Last : out Natural);
end Keel.USB.Device.Stack;
