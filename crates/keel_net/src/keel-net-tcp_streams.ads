--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.TCP_Streams (experimental): a TCP socket as a
--  Keel.Net.Stream.Stream_Handle, so MQTT and HTTP (written against
--  the stream) run on it; Keel.Net.TLS will be the other stream. The
--  stream reaches its network handle through its discriminant.
with Keel.Net.Backend; use Keel.Net.Backend;
with Keel.Net.Sockets;
with Keel.Net.Stream;

package Keel.Net.TCP_Streams is

   type TCP_Stream (Net : not null access Backend_Handle'Class) is
     new Keel.Net.Stream.Stream_Handle with private;

   procedure Open
     (S : in out TCP_Stream; Rx, Tx : Buffer_Access; Stat : out Net_Status);
   procedure Connect
     (S : in out TCP_Stream; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status);
   procedure Close (S : in out TCP_Stream; Stat : out Net_Status);
   function State_Of (S : TCP_Stream) return Sockets.Socket_State;
   function Slot_Of (S : TCP_Stream) return Socket_Slot;

   overriding procedure Read
     (S : in out TCP_Stream; Data : out Byte_Array;
      Got : out Natural; Stat : out Net_Status);
   overriding procedure Write
     (S : in out TCP_Stream; Data : Byte_Array;
      Sent : out Natural; Stat : out Net_Status);
   overriding function Is_Open (S : TCP_Stream) return Boolean;
   overriding function Available_Of (S : TCP_Stream) return Natural;
   overriding function Space_Of (S : TCP_Stream) return Natural;

private
   type TCP_Stream (Net : not null access Backend_Handle'Class) is
     new Keel.Net.Stream.Stream_Handle with record
      Socket : Sockets.TCP_Socket;
   end record;
end Keel.Net.TCP_Streams;
