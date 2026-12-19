--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.HTTP (experimental): a minimal HTTP/1.1 client for OTA
--  downloads and simple APIs (design section 2: GET and POST of
--  bounded bodies; section 12), in SPARK and proved free of run-time
--  errors. It runs over any Keel.Net.Stream (decision 4): plain TCP on
--  any backend, or Keel.Net.TLS. It never blocks: Start queues the
--  request, and Step writes what the stream takes and parses what it
--  delivers, a piece at a time. The caller owns the connection: one
--  request per Client at a time, and the server is asked to close
--  (Connection: close), so there is no connection pooling. Section
--  numbers are those of RFC 9112 (HTTP/1.1) and RFC 9110 (semantics).
with Keel.Net.Stream; use Keel.Net.Stream;

package Keel.Net.HTTP
  with SPARK_Mode
is
   type Method is (GET, HEAD, POST);

   type Client_State is
     (Idle,            --  nothing started, or Reset
      Sending,         --  the request is being written
      Receiving,       --  the request is out; the response is coming
      Body_Ready,      --  a piece of the body waits for Release
      Complete,        --  the whole response has been read
      Failed);

   --  How the response body is framed (RFC 9112 section 6.3)
   type Body_Framing is
     (No_Body,           --  HEAD, 1xx, 204, 304
      Content_Length,    --  Content-Length
      Chunked,           --  Transfer-Encoding: chunked
      Until_Close);      --  neither: the body ends when the server closes

   subtype Buffer_Size is Positive range 1 .. 2**24;
   --  Content-Length and chunk sizes are kept as 32-bit counts
   Max_Body_Length : constant := 2**32 - 1;

   --  Rx_Size bounds the status line and header section together, and
   --  the size of one body piece; Tx_Size bounds the request
   type Client (Rx_Size : Buffer_Size; Tx_Size : Buffer_Size)
   is limited private;

   No_Body_Data : constant Byte_Array (1 .. 0) := [others => 0];

   --  Queue "METHOD Path HTTP/1.1" with Host, Connection: close,
   --  Content-Length for a POST body, and the body, on Stream, which
   --  must already be connected. Extra_Headers, if not empty, is sent
   --  as given and must end with CRLF (for example a Range header for
   --  a resumed OTA download). Not_Connected: Stream is not open.
   --  In_Use: a request is in progress (not Idle, Complete or Failed).
   --  Invalid_Config: Host or Path empty, with a space, a control
   --  character or DEL; Extra_Headers not ending in CRLF, with a bare
   --  CR or LF or a control character, or naming Host, Connection,
   --  Content-Length or Transfer-Encoding; a body with GET or HEAD.
   --  No_Resources: the request is larger than Tx_Size.
   procedure Start
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Verb : Method; Host : String; Path : String; Stat : out Net_Status;
      Body_Data : Byte_Array := No_Body_Data;
      Extra_Headers : String := "");

   --  Write what is queued, read what has come, and parse. Ok or
   --  Would_Block: all is well; Would_Block while the response is not
   --  complete and the stream has nothing new. Body_Ready: a piece of
   --  the body is available through Next_Body until Release. Complete
   --  once (Stat Ok) when the whole response has been read. Otherwise
   --  Failed: Protocol_Error (a malformed status line, header, chunk
   --  or trailer, or both Content-Length and Transfer-Encoding),
   --  No_Resources (status line and headers larger than Rx_Size),
   --  Connection_Closed (the server closed before the body was
   --  complete, except with Until_Close framing), or the stream's own
   --  error. Not_Connected: Idle.
   procedure Step
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Stat : out Net_Status);

   --  The body piece Step stopped at, as places in the receive buffer
   --  (read them with Data_Of); valid until Release. Chunked bodies
   --  come one piece per chunk at most; others as they arrive.
   procedure Next_Body
     (C : Client; First, Last : out Natural; Found : out Boolean)
     with Post => (if Found then First in 1 .. Last
                     and then Last <= C.Rx_Size);

   --  Hand the piece back; Step may continue
   procedure Release (C : in out Client);

   --  Back to Idle, ready for another request on a new connection
   procedure Reset (C : in out Client);

   --  Bytes First .. Last of the receive buffer (indexed from 1)
   function Data_Of (C : Client; First, Last : Natural) return Byte_Array
     with Pre  => First >= 1 and then Last <= C.Rx_Size
                  and then First <= Last + 1,
          Post => Data_Of'Result'Length = Last + 1 - First;

   function State_Of (C : Client) return Client_State;
   --  The status code once the status line has been read; 0 before
   function Status_Code_Of (C : Client) return Natural
     with Post => Status_Code_Of'Result in 0 | 100 .. 999;
   function Framing_Of (C : Client) return Body_Framing;
   --  The Content-Length, when Framing_Of is Content_Length; else 0
   function Content_Length_Of (C : Client) return Long_Long_Integer
     with Post => Content_Length_Of'Result in 0 .. Max_Body_Length;
   --  Body bytes delivered so far, the current piece included
   function Body_Received_Of (C : Client) return Long_Long_Integer
     with Post => Body_Received_Of'Result in 0 .. Max_Body_Length;
   --  Why the client failed; Ok unless Failed
   function Error_Of (C : Client) return Net_Status
     with Post => (if State_Of (C) = Failed then Error_Of'Result /= Ok
                   else Error_Of'Result = Ok);

   ----------------------------------------------------------------
   --  The parsers, for tests and fuzzing. Input starts at its First.
   ----------------------------------------------------------------

   type Parse_Status is
     (Ok,
      Incomplete,   --  Input ends before the end of the line or section
      Malformed);

   --  RFC 9112 section 4: HTTP-version SP status-code SP
   --  [reason-phrase] CRLF. HTTP/1.0 and HTTP/1.1 only; a bare LF is
   --  accepted as the line end (section 2.2). Last: index of the
   --  line's last byte in Input.
   procedure Parse_Status_Line
     (Input : Byte_Array; Code : out Natural; Minor : out Natural;
      Last : out Natural; Stat : out Parse_Status)
     with Post => (if Stat = Ok
                   then Code in 100 .. 999 and then Minor in 0 .. 1
                        and then Last in Input'First .. Input'Last
                   else Code = 0);

   --  The header section after the status line (RFC 9112 section 5):
   --  field lines "name: value" then an empty line. Obsolete line
   --  folding is rejected (RFC 9112 section 5.2). Content_Length is
   --  -1 when absent; Has_Length and Chunked report what was found.
   --  Malformed: a bad field name, a control character in a value, a
   --  bad Content-Length, two different Content-Lengths, both
   --  Content-Length and Transfer-Encoding, a Transfer-Encoding other
   --  than "chunked", or Content-Length above Max_Body_Length.
   procedure Parse_Headers
     (Input : Byte_Array; Content_Length : out Long_Long_Integer;
      Chunked : out Boolean; Last : out Natural; Stat : out Parse_Status)
     with Post => (if Stat = Ok
                   then Content_Length in -1 .. Max_Body_Length
                        and then Last in Input'First .. Input'Last
                   else Content_Length = -1);

   --  A chunk-size line (RFC 9112 section 7.1): hex digits, optional
   --  chunk extensions (skipped), CRLF. Size above Max_Body_Length is
   --  Malformed.
   procedure Parse_Chunk_Size
     (Input : Byte_Array; Size : out Long_Long_Integer; Last : out Natural;
      Stat : out Parse_Status)
     with Post => (if Stat = Ok
                   then Size in 0 .. Max_Body_Length
                        and then Last in Input'First .. Input'Last
                   else Size = 0);

private
   type Phase is
     (P_Idle, P_Sending, P_Status, P_Headers, P_Body, P_Chunk_Size,
      P_Chunk_Data, P_Chunk_CRLF, P_Trailers, P_Complete, P_Failed);

   type Client (Rx_Size : Buffer_Size; Tx_Size : Buffer_Size)
   is limited record
      State       : Phase := P_Idle;
      Rx          : Byte_Array (1 .. Rx_Size) := [others => 0];
      Rx_Length   : Natural := 0;
      Tx          : Byte_Array (1 .. Tx_Size) := [others => 0];
      Tx_Length   : Natural := 0;
      Tx_Sent     : Natural := 0;
      Verb        : Method := GET;
      Code        : Natural := 0;
      Framing     : Body_Framing := No_Body;
      Length      : Long_Long_Integer := 0;   --  Content-Length
      Left        : Long_Long_Integer := 0;   --  of this body or chunk
      Received    : Long_Long_Integer := 0;
      Head_Parsed : Boolean := False;
      Held        : Boolean := False;
      Held_Size   : Natural := 0;
      Error       : Net_Status := Ok;
   end record
     with Type_Invariant => Valid (Client);

   procedure Clear (C : in out Client)
     with Post => Valid (C)
       and then C.State = P_Idle
       and then C.Rx_Length = 0
       and then C.Tx_Length = 0
       and then C.Tx_Sent = 0
       and then not C.Held
       and then C.Held_Size = 0
       and then C.Code = 0
       and then C.Error = Ok
       and then C.Received = 0
       and then C.Left = 0
       and then C.Length = 0;

   function Valid (C : Client) return Boolean is
     (C.Rx_Length <= C.Rx_Size and then C.Tx_Length <= C.Tx_Size
      and then C.Tx_Sent <= C.Tx_Length
      and then C.Held_Size <= C.Rx_Length
      and then (if C.Held then C.Held_Size > 0 and then C.State = P_Body)
      and then C.Code in 0 | 100 .. 999
      and then C.Length in 0 .. Max_Body_Length
      and then C.Left in 0 .. Max_Body_Length
      and then C.Received in 0 .. Max_Body_Length
      and then (C.State = P_Failed) = (C.Error /= Ok));

   function State_Of (C : Client) return Client_State is
     (case C.State is
        when P_Idle => Idle,
        when P_Sending => Sending,
        when P_Status | P_Headers | P_Chunk_Size | P_Chunk_CRLF
           | P_Trailers => Receiving,
        when P_Body | P_Chunk_Data =>
           (if C.Held then Body_Ready else Receiving),
        when P_Complete => Complete,
        when P_Failed => Failed);
   function Status_Code_Of (C : Client) return Natural is (C.Code);
   function Framing_Of (C : Client) return Body_Framing is (C.Framing);
   function Content_Length_Of (C : Client) return Long_Long_Integer is
     (if C.Framing = Content_Length then C.Length else 0);
   function Body_Received_Of (C : Client) return Long_Long_Integer is
     (C.Received);
   function Error_Of (C : Client) return Net_Status is (C.Error);
end Keel.Net.HTTP;
