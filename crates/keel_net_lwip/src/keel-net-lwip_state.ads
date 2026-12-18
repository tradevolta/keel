--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.LWIP_State (experimental): proved SPARK checks for the
--  boundary between Keel.Net.LWIP and the lwIP C shim: configuration
--  validation, Ethernet frame bounds, slot numbering, millisecond
--  time conversion and mapping of shim codes, slot states and failure
--  reasons to Keel.Net values.
with Interfaces;
with Keel.Net.Backend;
with Keel.Net.Link;
with Keel.Time;

package Keel.Net.LWIP_State
  with SPARK_Mode
is
   use type Keel.Net.Backend.Socket_State;

   --  Shim return codes matching keel_lwip_shim.h
   Shim_Ok          : constant := 0;
   Shim_Would_Block : constant := -1;
   Shim_No_Slot     : constant := -2;
   Shim_Bad_Arg     : constant := -3;
   Shim_Not_Open    : constant := -4;
   Shim_No_Mem      : constant := -5;
   Shim_Io_Err      : constant := -6;
   Shim_In_Use      : constant := -7;

   function Map_Shim_Code (Code : Integer) return Net_Status
     with Post => (if Code = Shim_Ok then Map_Shim_Code'Result = Ok);

   --  Static settings need an address and a netmask; DHCP settings
   --  are always acceptable. Either way the link needs a MAC address.
   function Is_Valid_Config
     (Config : Settings; MAC : Link.MAC_Address) return Boolean;

   --  A frame the link may hand to lwIP or lwIP may hand to the link
   function Is_Valid_Frame_Length (Length : Natural) return Boolean is
     (Length in Link.Min_Frame_Length .. Link.Max_Frame_Length);

   --  Shim slot indexes 0 .. 7 are backend slots 1 .. 8
   function Slot_Of_Index (Index : Integer) return Backend.Socket_Slot;

   function Index_Of_Slot (Slot : Backend.Valid_Slot) return Integer;

   --  lwIP counts milliseconds in 32 bits; Keel.Time is microseconds
   function Milliseconds_Of (Now : Keel.Time.Time)
     return Interfaces.Unsigned_32
     with Pre =>
       Long_Long_Integer (Now) <= Long_Long_Integer (Keel.Time.Max_Clock);

   --  Shim slot state 0 .. 6, as Keel.Net.Backend.Socket_State
   function State_Of_Code (Code : Integer) return Backend.Socket_State;

   --  Shim failure reason: a Net_Status position (0 Ok, 8 Timeout,
   --  10 Connection_Refused, 12 Connection_Reset, 13 Unreachable)
   function Reason_Of_Code (Code : Integer) return Net_Status;

   --  Link state from the shim: 0 down, 1 up, 2 address ready
   function Link_Of_Code (Code : Integer) return Link_State;
end Keel.Net.LWIP_State;
