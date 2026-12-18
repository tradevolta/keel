--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.Link (experimental): the MCU-agnostic Ethernet link
--  boundary under Keel.Net.LWIP (docs/design/iot-networking.md,
--  section 6.1). A link driver (the Pico 2 W's CYW43, an ESP32-P4
--  EMAC, ESP32-S3 or other Wi-Fi MAC, a host virtual wire) derives
--  from Link_Handle and moves whole Ethernet frames, without the
--  FCS. It lives in keel_net, not in keel_net_lwip, so a driver crate
--  depends only on keel_net and never on lwIP.
--
--  The monotonic clock is not part of the link: Keel.Net.Poll already
--  receives Now (Keel.Time, microseconds), and the backend hands lwIP
--  its milliseconds.
package Keel.Net.Link
  with SPARK_Mode
is
   type MAC_Address is array (1 .. 6) of Byte;
   No_MAC : constant MAC_Address := [others => 0];

   --  14-byte header plus 1500-byte payload, or 1518 with a VLAN tag
   Max_Frame_Length : constant := 1518;
   Min_Frame_Length : constant := 14;

   type Link_Handle is abstract tagged limited null record;

   --  Send one frame. Would_Block: the link cannot take it now (the
   --  frame is dropped and TCP resends it). Not_Ready: link down.
   procedure Send_Frame
     (L : in out Link_Handle; Frame : Byte_Array; Stat : out Net_Status)
   is abstract
     with Pre'Class => Frame'Length in Min_Frame_Length .. Max_Frame_Length;

   --  Take the oldest received frame into Frame (at least
   --  Max_Frame_Length bytes). Got = 0 and Stat = Ok when none waits;
   --  a frame that does not fit is dropped and reported Io_Error.
   procedure Receive_Frame
     (L : in out Link_Handle; Frame : out Byte_Array; Got : out Natural;
      Stat : out Net_Status) is abstract
     with Pre'Class => Frame'Length >= Max_Frame_Length,
          Post'Class => Got <= Frame'Length
                        and then (if Stat /= Ok then Got = 0);

   function Hardware_Address_Of (L : Link_Handle) return MAC_Address
   is abstract;

   --  Carrier present (cable in, Wi-Fi associated)
   function Is_Up (L : Link_Handle) return Boolean is abstract;
end Keel.Net.Link;
