--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net (experimental): networking as a device handle, as
--  docs/design/iot-networking.md describes. A Net_Handle is opened
--  with Settings, driven by a non-blocking Poll and asked with the
--  _Of getters; sockets (Keel.Net.Sockets) are opened on it. Every
--  call reports a Net_Status and nothing raises. A backend
--  (Keel.Net.W5500, the host fake Keel.Net.Fake, later lwIP and a
--  lwIP, a coprocessor) derives from Keel.Net.Backend.Backend_Handle.
with Interfaces;
with Keel.Device;
with Keel.Time;

package Keel.Net
  with Pure, SPARK_Mode
is
   subtype Byte is Interfaces.Unsigned_8;
   --  Bounded so that every array's Length is a Natural
   subtype Buffer_Index is Natural range 0 .. 2**30 - 1;
   type Byte_Array is array (Buffer_Index range <>) of Byte;

   --  Decision 2 of the design: Keel.Device.Status's values first, in
   --  the same order, then the networking ones; Keel.Device.Status
   --  itself is unchanged.
   --  Would_Block: nothing to read or no room to write yet; try
   --  after Poll. Timeout: a deadline passed. Not_Connected: the
   --  socket is not connected. Connection_Refused: the peer refused.
   --  Connection_Closed: the peer closed and the data is drained.
   --  Connection_Reset: reset or aborted. Unreachable: no route or
   --  the link is down. No_Resources: no free socket slot or room.
   --  Name_Not_Resolved: DNS failed. Protocol_Error: malformed or
   --  out-of-order input from the peer. Security_Error: TLS,
   --  certificate or signature failure (phase 2).
   type Net_Status is
     (Ok,
      In_Use,
      Not_Open,
      Not_Supported,
      Invalid_Config,
      Io_Error,
      Not_Ready,
      Would_Block,
      Timeout,
      Not_Connected,
      Connection_Refused,
      Connection_Closed,
      Connection_Reset,
      Unreachable,
      No_Resources,
      Name_Not_Resolved,
      Protocol_Error,
      Security_Error);

   subtype Device_Status is Net_Status range Ok .. Not_Ready;

   --  A device-layer result (from a bus under a backend), by name
   function To_Net_Status (S : Keel.Device.Status) return Device_Status is
     (case S is
         when Keel.Device.Ok             => Ok,
         when Keel.Device.In_Use         => In_Use,
         when Keel.Device.Not_Open       => Not_Open,
         when Keel.Device.Not_Supported  => Not_Supported,
         when Keel.Device.Invalid_Config => Invalid_Config,
         when Keel.Device.Io_Error       => Io_Error,
         when Keel.Device.Not_Ready      => Not_Ready);

   type Link_State is (Link_Down, Link_Up, Address_Ready);

   type IPv4_Address is array (1 .. 4) of Byte;
   Any_Address : constant IPv4_Address := [others => 0];

   type Port_Number is range 0 .. 65_535;

   --  DHCP is not in phase 1 of the design: backends that have no
   --  DHCP client answer Open with Not_Supported for it.
   type Address_Mode is (Static, DHCP);

   type Settings is record
      Mode    : Address_Mode := DHCP;
      Address : IPv4_Address := Any_Address;
      Netmask : IPv4_Address := Any_Address;
      Gateway : IPv4_Address := Any_Address;
      --  Where Keel.Net.DNS sends its queries
      DNS     : IPv4_Address := Any_Address;
   end record;

   type Net_Handle is abstract tagged limited private;

   procedure Open
     (N : in out Net_Handle; Config : Settings; Stat : out Net_Status)
   is abstract;

   procedure Close (N : in out Net_Handle; Stat : out Net_Status)
   is abstract;

   --  Drive the backend once: move received data into socket
   --  buffers, send queued data, run timers. Never blocks. Call it
   --  from the main loop, or from one Jorvik periodic task.
   procedure Poll
     (N : in out Net_Handle; Now : Keel.Time.Time; Stat : out Net_Status)
   is abstract;

   function Is_Open (N : Net_Handle'Class) return Boolean;
   function Settings_Of (N : Net_Handle'Class) return Settings;
   function Link_State_Of (N : Net_Handle'Class) return Link_State;
   function Address_Of (N : Net_Handle'Class) return IPv4_Address;

private
   --  Backends (child packages) keep these up to date
   type Net_Handle is abstract tagged limited record
      Opened  : Boolean := False;
      Config  : Settings;
      Link    : Link_State := Link_Down;
      Address : IPv4_Address := Any_Address;
   end record;

   function Is_Open (N : Net_Handle'Class) return Boolean is (N.Opened);
   function Settings_Of (N : Net_Handle'Class) return Settings is
     (N.Config);
   function Link_State_Of (N : Net_Handle'Class) return Link_State is
     (N.Link);
   function Address_Of (N : Net_Handle'Class) return IPv4_Address is
     (N.Address);
end Keel.Net;
