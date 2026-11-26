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
