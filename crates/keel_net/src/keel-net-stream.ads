--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.Stream (experimental): the byte stream that plain TCP and
--  TLS both present, so MQTT and the HTTP client are written once
--  (decision 4 of the design). Non-blocking like the socket calls:
--  Would_Block when there is nothing yet, Connection_Closed after an
--  orderly close. Got and Sent count bytes from Data'First.
--  Keel.Net.TCP_Streams adapts a TCP socket; Keel.Net.TLS (phase 2)
--  will wrap a stream and be one.
package Keel.Net.Stream
  with SPARK_Mode
is
   type Stream_Handle is abstract tagged limited null record;

   procedure Read
     (S : in out Stream_Handle; Data : out Byte_Array;
      Got : out Natural; Stat : out Net_Status) is abstract
     with Post'Class => Got <= Data'Length
                        and then (if Stat /= Ok then Got = 0);

   procedure Write
     (S : in out Stream_Handle; Data : Byte_Array;
      Sent : out Natural; Stat : out Net_Status) is abstract
     with Post'Class => Sent <= Data'Length
                        and then (if Stat /= Ok then Sent = 0);

   function Is_Open (S : Stream_Handle) return Boolean is abstract;
   --  Bytes received and not yet read
   function Available_Of (S : Stream_Handle) return Natural is abstract;
   --  Bytes Write can take now
   function Space_Of (S : Stream_Handle) return Natural is abstract;
end Keel.Net.Stream;
