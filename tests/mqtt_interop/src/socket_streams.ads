--  SPDX-License-Identifier: Apache-2.0
--  A Keel.Net.Stream over a real host TCP socket (GNAT.Sockets), non-
--  blocking, for the interop test only.
with GNAT.Sockets;
with Keel.Net;        use Keel.Net;
with Keel.Net.Stream; use Keel.Net.Stream;

package Socket_Streams is
   type Socket_Stream is new Stream_Handle with record
      Socket : GNAT.Sockets.Socket_Type := GNAT.Sockets.No_Socket;
      Open   : Boolean := False;
   end record;

   --  Connect to 127.0.0.1:Port; False if nothing listens there
   procedure Connect (S : in out Socket_Stream; Port : Natural;
                      Done : out Boolean);
   procedure Close (S : in out Socket_Stream);

   overriding procedure Read
     (S : in out Socket_Stream; Data : out Byte_Array; Got : out Natural;
      Stat : out Net_Status);
   overriding procedure Write
     (S : in out Socket_Stream; Data : Byte_Array; Sent : out Natural;
      Stat : out Net_Status);
   overriding function Is_Open (S : Socket_Stream) return Boolean is
     (S.Open);
   overriding function Available_Of (S : Socket_Stream) return Natural is (0);
   overriding function Space_Of (S : Socket_Stream) return Natural is
     (65_536);

   --  A port nothing listens on now
   function Free_Port return Natural;
end Socket_Streams;
