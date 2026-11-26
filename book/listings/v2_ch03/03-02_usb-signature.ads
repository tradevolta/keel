--  What the device stack needs from a controller. Endpoint 0 is
--  open from Connect; Open opens the others. The controller keeps
--  the data toggles. Stall with On => False clears a halt and
--  sets the endpoint's toggle back to DATA0 (9.4.5).
generic
   type Controller (<>) is limited private;
   with procedure Poll (C : in out Controller; E : out Event);
   with procedure Open
     (C    : in out Controller;
      E    : Endpoint;
      Kind : Transfer_Type;
      Size : Packet_Length);
   with procedure Send
     (C : in out Controller; N : Endpoint_Number; Data : Byte_Array);
   with procedure Arm (C : in out Controller; N : Endpoint_Number);
   with procedure Take
     (C     : in out Controller;
      N     : Endpoint_Number;
      Data  : out Byte_Array;
      Count : out Packet_Length);
   with procedure Stall
     (C : in out Controller; E : Endpoint; On : Boolean);
   with procedure Set_Address
     (C : in out Controller; A : Device_Address);
   with procedure Connect (C : in out Controller; On : Boolean);
package Controller_Signature is
   pragma Warnings (Off, Poll);
   pragma Warnings (Off, Open);
   pragma Warnings (Off, Send);
   pragma Warnings (Off, Arm);
   pragma Warnings (Off, Take);
   pragma Warnings (Off, Stall);
   pragma Warnings (Off, Set_Address);
   pragma Warnings (Off, Connect);
end Controller_Signature;
