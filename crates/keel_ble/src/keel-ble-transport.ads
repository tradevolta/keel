--  SPDX-License-Identifier: Apache-2.0
--  Keel.BLE.Transport (experimental): HCI transport interface.
--  Packets are H4 (type octet + payload). Send and Receive never
--  block. A backend (the host fake, the CYW43439) derives from
--  Transport_Handle.
package Keel.BLE.Transport is

   Max_Packet : constant := 260;

   type Transport_Handle is abstract tagged limited private;

   procedure Open (T : in out Transport_Handle; Stat : out BLE_Status)
   is abstract;

   procedure Close (T : in out Transport_Handle; Stat : out BLE_Status)
   is abstract;

   --  Queue one H4 packet. Would_Block: the controller cannot take
   --  it now. Invalid_Config: empty or longer than Max_Packet.
   procedure Send
     (T      : in out Transport_Handle;
      Packet : Byte_Array;
      Stat   : out BLE_Status)
   is abstract;

   --  Take the oldest received H4 packet. Got = 0 and Ok when none
   --  waits. A packet that does not fit is Protocol_Error.
   procedure Receive
     (T      : in out Transport_Handle;
      Packet : out Byte_Array;
      Got    : out Natural;
      Stat   : out BLE_Status)
   is abstract;

   --  Drive the backend once (poll the controller, drain IRQs)
   procedure Service
     (T : in out Transport_Handle; Stat : out BLE_Status)
   is abstract;

   function Is_Open (T : Transport_Handle'Class) return Boolean;

   --  Backends in other packages set the open flag through these
   procedure Mark_Open
     (T : in out Transport_Handle'Class; Value : Boolean);
   function Open_Flag (T : Transport_Handle'Class) return Boolean;

private
   type Transport_Handle is abstract tagged limited record
      Opened : Boolean := False;
   end record;
end Keel.BLE.Transport;
