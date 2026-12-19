--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.CYW43 (experimental): the Pico 2 W CYW43439 as a
--  Keel.Net.Link. All RP2350 and CYW43 glue stays in this crate.
--  lwIP talks to the chip only through Send_Frame, Receive_Frame,
--  Hardware_Address_Of and Is_Up. Join is asynchronous: Open brings
--  the chip up, Join starts association, Service (also called from
--  the link operations) runs the driver, and Is_Up is true once
--  associated.
with Keel.Net.Link; use Keel.Net.Link;

package Keel.Net.CYW43 is

   type Auth_Mode is (Open_Network, WPA2_PSK);

   type CYW43_Handle is new Link_Handle with private;

   --  Power the CYW43439, download firmware, read the MAC. Needs
   --  Keel.GPIO.RP2350.Enable and Keel.Time.Bare started.
   --  In_Use: already open.
   procedure Open (L : in out CYW43_Handle; Stat : out Net_Status);

   --  Power the chip down
   procedure Close (L : in out CYW43_Handle; Stat : out Net_Status);

   --  Start associating with SSID. Empty Key: open network.
   --  Invalid_Config: SSID or key length. Not_Open: Open not done.
   procedure Join
     (L    : in out CYW43_Handle;
      SSID : String;
      Key  : String;
      Stat : out Net_Status;
      Auth : Auth_Mode := WPA2_PSK);

   procedure Leave (L : in out CYW43_Handle; Stat : out Net_Status);

   --  Run the CYW43 driver once (events, received frames)
   procedure Service (L : in out CYW43_Handle; Stat : out Net_Status);

   function Join_Failed (L : CYW43_Handle) return Boolean;

   overriding procedure Send_Frame
     (L : in out CYW43_Handle; Frame : Byte_Array; Stat : out Net_Status);
   overriding procedure Receive_Frame
     (L : in out CYW43_Handle; Frame : out Byte_Array; Got : out Natural;
      Stat : out Net_Status);
   overriding function Hardware_Address_Of
     (L : CYW43_Handle) return MAC_Address;
   overriding function Is_Up (L : CYW43_Handle) return Boolean;

private
   type CYW43_Handle is new Link_Handle with record
      Opened   : Boolean := False;
      Joining  : Boolean := False;
      Failed   : Boolean := False;
      MAC      : MAC_Address := No_MAC;
   end record;
end Keel.Net.CYW43;
