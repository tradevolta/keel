--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.Coprocessor (experimental): a Keel.Net backend for an
--  ESP32 network coprocessor over SPI (docs/design/iot-networking.md
--  sections 8 and 4.3). The coprocessor is the SPI peripheral; the
--  MCU clocks each transfer; a coprocessor-driven data-ready GPIO
--  tells the MCU when to clock; chip select bounds each transaction
--  (decision 6). The crate names no MCU: a Pico 2 W, an ESP32-P4
--  host, or an ESP32-S31 host supplies any Keel.Device SPI handle
--  and GPIO pin. TLS ends on the Ada MCU (decision 7).
with Interfaces;
with Keel.Time;
with Keel.Device.GPIO;
with Keel.Device.SPI_Bus;
with Keel.Net.Backend; use Keel.Net.Backend;
with Keel.Net.Coprocessor_Frames;
with Keel.Net.Coprocessor_Link;

package Keel.Net.Coprocessor is

   type Coprocessor_Handle
     (Bus   : not null access Keel.Device.SPI_Bus.SPI_Handle'Class;
      Ready : not null access Keel.Device.GPIO.GPIO_Pin)
   is new Backend_Handle with private;

   --  Hello the coprocessor, then Poll until Ready. Not_Open: the
   --  SPI handle or the data-ready pin is not open. DHCP is accepted:
   --  the coprocessor runs the address client.
   overriding procedure Open
     (N : in out Coprocessor_Handle; Config : Settings;
      Stat : out Net_Status);
   overriding procedure Close
     (N : in out Coprocessor_Handle; Stat : out Net_Status);
   --  Clock a frame when data is ready or a request is waiting, run
   --  retries, apply events, then Service the sockets
   overriding procedure Poll
     (N : in out Coprocessor_Handle; Now : Keel.Time.Time;
      Stat : out Net_Status);

   overriding procedure Acquire_Slot
     (B : in out Coprocessor_Handle; Kind : Transport;
      Slot : out Socket_Slot; Stat : out Net_Status);
   overriding procedure Release_Slot
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      Stat : out Net_Status);
   overriding procedure Start_Connect
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      To : IPv4_Address; Port : Port_Number; Stat : out Net_Status);
   overriding procedure Start_Listen
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status);
   overriding procedure Bind_UDP
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status);
   overriding procedure Start_Close
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      Stat : out Net_Status);
   overriding procedure Slot_State
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      State : out Socket_State; Reason : out Net_Status);
   overriding procedure Pull
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural; Stat : out Net_Status);
   overriding procedure Push
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      From : Byte_Array; Sent : out Natural; Stat : out Net_Status);
   overriding procedure Pending_Datagram
     (B : in out Coprocessor_Handle; Slot : Valid_Slot; Size : out Natural);
   overriding procedure Pull_Datagram
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural;
      From : out IPv4_Address; Port : out Port_Number;
      Stat : out Net_Status);
   overriding procedure Push_Datagram
     (B : in out Coprocessor_Handle; Slot : Valid_Slot;
      Data : Byte_Array; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status);

   function Handshake_Ready (N : Coprocessor_Handle) return Boolean;
   function Dropped_Of (N : Coprocessor_Handle) return Natural;
   function Phase_Of (N : Coprocessor_Handle)
     return Keel.Net.Coprocessor_Link.Link_Phase;

   --  Matter commands (section 8.4). One outstanding at a time, like
   --  every other request. Poll delivers the reply.
   procedure Matter_Start
     (N : in out Coprocessor_Handle; Stat : out Net_Status);
   procedure Matter_Set_Attribute
     (N : in out Coprocessor_Handle;
      Endpoint : Interfaces.Unsigned_16;
      Cluster, Attribute : Interfaces.Unsigned_32;
      Value : Byte_Array; Stat : out Net_Status);
   procedure Matter_Get_Attribute
     (N : in out Coprocessor_Handle;
      Endpoint : Interfaces.Unsigned_16;
      Cluster, Attribute : Interfaces.Unsigned_32;
      Stat : out Net_Status);
   procedure Matter_Open_Commissioning
     (N : in out Coprocessor_Handle; Stat : out Net_Status);
   procedure Matter_Factory_Reset
     (N : in out Coprocessor_Handle; Stat : out Net_Status);

   --  Last Matter reply or event, as payload bounds. Have is False
   --  when none waits. The view is valid until the next Poll.
   procedure Next_Matter
     (N : Coprocessor_Handle;
      Command : out Interfaces.Unsigned_16;
      Payload : out Keel.Net.Coprocessor_Frames.Payload_Buffer;
      Length : out Keel.Net.Coprocessor_Frames.Payload_Length;
      Have : out Boolean);

   procedure Provision_WiFi
     (N : in out Coprocessor_Handle; SSID, Key : Byte_Array;
      Stat : out Net_Status);

private
   Max_Hold : constant := 512;

   type Hold_Buffer is array (0 .. Max_Hold - 1) of Byte;

   type Slot_Hold is record
      Used    : Boolean := False;
      Kind    : Transport := TCP;
      State   : Socket_State := Closed;
      Reason  : Net_Status := Ok;
      Rx      : Hold_Buffer := [others => 0];
      Rx_Len  : Natural := 0;
      U_From  : IPv4_Address := Any_Address;
      U_Port  : Port_Number := 0;
      U_Len   : Natural := 0;
      Has_UDP : Boolean := False;
   end record;
   type Hold_Table is array (Valid_Slot) of Slot_Hold;

   type Coprocessor_Handle
     (Bus   : not null access Keel.Device.SPI_Bus.SPI_Handle'Class;
      Ready : not null access Keel.Device.GPIO.GPIO_Pin)
   is new Backend_Handle with record
      Link      : Keel.Net.Coprocessor_Link.Link;
      Holds     : Hold_Table;
      Hello_Done : Boolean := False;
      Matter_Have : Boolean := False;
      Matter_Cmd  : Interfaces.Unsigned_16 := 0;
      Matter_Pay  : Keel.Net.Coprocessor_Frames.Payload_Buffer :=
        [others => 0];
      Matter_Len  : Keel.Net.Coprocessor_Frames.Payload_Length := 0;
      Last_Now    : Keel.Time.Time := 0;
   end record;
end Keel.Net.Coprocessor;
