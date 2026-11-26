--  SPDX-License-Identifier: Apache-2.0
--  A capture file in Linux usbmon's format (pcap link type 220), so
--  Wireshark and tshark decode the test's transfers as they would a
--  capture of the real device on a Linux host
with Keel.USB; use Keel.USB;

package USB_Capture is
   procedure Create (Path : String);

   --  A control transfer: the setup and data the host sent, or the
   --  data the device sent back; Stalled ends it with -EPIPE
   procedure Control
     (Device  : Device_Address;
      Setup   : Setup_Bytes;
      Data    : Byte_Array;
      Stalled : Boolean);

   --  A bulk or interrupt packet, either way
   procedure Packet
     (Device : Device_Address;
      E      : Endpoint;
      Kind   : Transfer_Type;
      Data   : Byte_Array);

   procedure Close;
end USB_Capture;
