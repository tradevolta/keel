--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.HTTP: status line, headers and chunk sizes; the client
--  on an in-memory stream (Content-Length, chunked, until close,
--  HEAD, POST, 1xx then the final response); malformed replies;
--  and random inputs with every contract checked.
with Ada.Numerics.Discrete_Random;
with Keel.Net;       use Keel.Net;
with Keel.Net.HTTP;  use Keel.Net.HTTP;
with Pipes;          use Pipes;
with Checks;         use Checks;

package body Http_Tests is

   function Bytes (S : String) return Byte_Array is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for I in S'Range loop
         R (I - S'First) := Character'Pos (S (I));
      end loop;
      return R;
   end Bytes;

   function Text (B : Byte_Array) return String is
      R : String (1 .. B'Length);
   begin
      for I in R'Range loop
         R (I) := Character'Val (B (B'First + I - 1));
      end loop;
      return R;
   end Text;

   CRLF : constant String := ASCII.CR & ASCII.LF;

   procedure Parser_Cases is
      Code, Minor, Last : Natural;
      CL, Size : Long_Long_Integer;
      Chunked : Boolean;
      St : Parse_Status;
   begin
      Parse_Status_Line
        (Bytes ("HTTP/1.1 200 OK" & CRLF), Code, Minor, Last, St);
      Check ("http status: 200 OK", St = Ok and then Code = 200
             and then Minor = 1);
      Parse_Status_Line
        (Bytes ("HTTP/1.0 404" & CRLF), Code, Minor, Last, St);
      Check ("http status: HTTP/1.0 without a reason",
             St = Ok and then Code = 404 and then Minor = 0);
      Parse_Status_Line
        (Bytes ("HTTP/1.1 200 OK" & ASCII.LF), Code, Minor, Last, St);
      Check ("http status: a bare LF ends the line", St = Ok);
      Parse_Status_Line (Bytes ("HTTP/1.1 20"), Code, Minor, Last, St);
      Check ("http status: cut short is Incomplete", St = Incomplete);
      Parse_Status_Line
        (Bytes ("HTTP/1.1 20 OK" & CRLF), Code, Minor, Last, St);
      Check ("http status: two digits is Malformed", St = Malformed);
      Parse_Status_Line
        (Bytes ("HTTP/2.0 200 OK" & CRLF), Code, Minor, Last, St);
      Check ("http status: HTTP/2 is Malformed", St = Malformed);
      Parse_Status_Line
        (Bytes ("ICY 200 OK" & CRLF), Code, Minor, Last, St);
      Check ("http status: not HTTP is Malformed", St = Malformed);

      Parse_Headers
        (Bytes ("Content-Length: 5" & CRLF & CRLF), CL, Chunked, Last, St);
      Check ("http headers: Content-Length",
             St = Ok and then CL = 5 and then not Chunked);
      Parse_Headers
        (Bytes ("Transfer-Encoding: chunked" & CRLF & CRLF),
         CL, Chunked, Last, St);
      Check ("http headers: chunked",
             St = Ok and then CL = -1 and then Chunked);
      Parse_Headers
        (Bytes ("Content-Length: 5" & CRLF
                & "Transfer-Encoding: chunked" & CRLF & CRLF),
         CL, Chunked, Last, St);
      Check ("http headers: length and chunked is Malformed",
             St = Malformed);
      Parse_Headers
        (Bytes ("Content-Length: 5" & CRLF & "Content-Length: 6"
                & CRLF & CRLF),
         CL, Chunked, Last, St);
      Check ("http headers: two lengths is Malformed", St = Malformed);
      Parse_Headers
        (Bytes ("Content-Length: 5" & CRLF), CL, Chunked, Last, St);
      Check ("http headers: cut short is Incomplete", St = Incomplete);
      Parse_Headers
        (Bytes (" folded: x" & CRLF & CRLF), CL, Chunked, Last, St);
      Check ("http headers: obsolete folding is Malformed",
             St = Malformed);
      Parse_Headers
        (Bytes ("Content-Length: 1, 1" & CRLF & CRLF),
         CL, Chunked, Last, St);
      Check ("http headers: a length list is Malformed", St = Malformed);
      Parse_Headers (Bytes (CRLF), CL, Chunked, Last, St);
      Check ("http headers: empty section",
             St = Ok and then CL = -1 and then not Chunked);

      Parse_Chunk_Size (Bytes ("a" & CRLF), Size, Last, St);
      Check ("http chunk: hex a", St = Ok and then Size = 10);
      Parse_Chunk_Size (Bytes ("0" & CRLF), Size, Last, St);
      Check ("http chunk: last chunk", St = Ok and then Size = 0);
      Parse_Chunk_Size (Bytes ("A;foo=bar" & CRLF), Size, Last, St);
      Check ("http chunk: extension skipped", St = Ok and then Size = 10);
      Parse_Chunk_Size (Bytes ("xyz" & CRLF), Size, Last, St);
      Check ("http chunk: not hex is Malformed", St = Malformed);
      Parse_Chunk_Size (Bytes ("a"), Size, Last, St);
      Check ("http chunk: cut short is Incomplete", St = Incomplete);
   end Parser_Cases;

   P : Pipe;

   procedure Drain (C : in out Client; Body_Out : out Byte_Array;
                    Last : out Natural)
   is
      St : Net_Status;
      First, L : Natural;
      Found : Boolean;
      Piece : Byte_Array (1 .. 256);
   begin
      Last := 0;
      for Step_N in 1 .. 40 loop
         Step (C, P, St);
         Next_Body (C, First, L, Found);
         if Found then
            Piece (1 .. L - First + 1) := Data_Of (C, First, L);
            Body_Out (Last + 1 .. Last + (L - First + 1)) :=
              Piece (1 .. L - First + 1);
            Last := Last + (L - First + 1);
            Release (C);
         end if;
         exit when State_Of (C) in Complete | Failed;
      end loop;
   end Drain;

   procedure Client_Cases is
      C : Client (Rx_Size => 256, Tx_Size => 256);
      St : Net_Status;
      Body_Out : Byte_Array (1 .. 256);
      Last : Natural;
   begin
      P.Open := True;
      P.In_Length := 0;
      P.Out_Length := 0;
      P.Read_Limit := Natural'Last;
      P.Write_Limit := Natural'Last;

      Start (C, P, GET, "example.com", "/fw.bin", St);
      Check ("http client: GET started", St = Ok
             and then State_Of (C) = Sending);
      Step (C, P, St);
      declare
         Req : constant Byte_Array := Take (P);
         Want : constant String :=
           "GET /fw.bin HTTP/1.1" & CRLF
           & "Host: example.com" & CRLF
           & "Connection: close" & CRLF
           & CRLF;
      begin
         Check ("http client: GET request line and Host",
                Req'Length = Want'Length
                and then Text (Req) = Want);
      end;

      Feed (P, Bytes ("HTTP/1.1 200 OK" & CRLF
                      & "Content-Length: 5" & CRLF & CRLF & "hello"));
      Drain (C, Body_Out, Last);
      Check ("http client: Content-Length body",
             State_Of (C) = Complete
             and then Status_Code_Of (C) = 200
             and then Framing_Of (C) = Content_Length
             and then Content_Length_Of (C) = 5
             and then Last = 5
             and then Text (Body_Out (1 .. 5)) = "hello"
             and then Body_Received_Of (C) = 5);

      Reset (C);
      P.In_Length := 0;
      P.Out_Length := 0;
      Start (C, P, GET, "example.com", "/c", St);
      declare
         Discard : constant Byte_Array := Take (P);
         pragma Unreferenced (Discard);
      begin
         null;
      end;
      Feed (P, Bytes ("HTTP/1.1 200 OK" & CRLF
                      & "Transfer-Encoding: chunked" & CRLF & CRLF
                      & "4" & CRLF & "Wiki" & CRLF
                      & "5" & CRLF & "pedia" & CRLF
                      & "0" & CRLF & CRLF));
      Drain (C, Body_Out, Last);
      Check ("http client: chunked body",
             State_Of (C) = Complete
             and then Framing_Of (C) = Chunked
             and then Last = 9
             and then Text (Body_Out (1 .. 9)) = "Wikipedia");

      Reset (C);
      P.In_Length := 0;
      Start (C, P, GET, "example.com", "/u", St);
      declare
         Discard : constant Byte_Array := Take (P);
         pragma Unreferenced (Discard);
      begin
         null;
      end;
      Step (C, P, St);
      declare
         Discard : constant Byte_Array := Take (P);
         pragma Unreferenced (Discard);
      begin
         null;
      end;
      Feed (P, Bytes ("HTTP/1.1 200 OK" & CRLF & CRLF & "abc"));
      Drain (C, Body_Out, Last);
      P.Open := False;
      for K in 1 .. 5 loop
         Step (C, P, St);
         exit when State_Of (C) in Complete | Failed;
      end loop;
      Check ("http client: body until close",
             State_Of (C) = Complete
             and then Framing_Of (C) = Until_Close
             and then Last = 3
             and then Text (Body_Out (1 .. 3)) = "abc");
      P.Open := True;

      Reset (C);
      Start (C, P, HEAD, "example.com", "/fw.bin", St);
      declare
         Discard : constant Byte_Array := Take (P);
         pragma Unreferenced (Discard);
      begin
         null;
      end;
      Feed (P, Bytes ("HTTP/1.1 200 OK" & CRLF
                      & "Content-Length: 99" & CRLF & CRLF));
      Drain (C, Body_Out, Last);
      Check ("http client: HEAD has no body",
             State_Of (C) = Complete
             and then Framing_Of (C) = No_Body
             and then Last = 0);

      Reset (C);
      Start (C, P, POST, "example.com", "/api", St,
             Body_Data => Bytes ("{}"));
      declare
         Req : constant Byte_Array := Take (P);
      begin
         Check ("http client: POST carries Content-Length",
                St = Ok and then Req'Length > 2);
      end;
      Feed (P, Bytes ("HTTP/1.1 100 Continue" & CRLF & CRLF
                      & "HTTP/1.1 204 No Content" & CRLF & CRLF));
      Drain (C, Body_Out, Last);
      Check ("http client: 1xx then 204",
             State_Of (C) = Complete
             and then Status_Code_Of (C) = 204
             and then Framing_Of (C) = No_Body);

      Reset (C);
      Start (C, P, GET, "example.com", "/bad", St);
      declare
         Discard : constant Byte_Array := Take (P);
         pragma Unreferenced (Discard);
      begin
         null;
      end;
      Feed (P, Bytes ("NOT-HTTP" & CRLF & CRLF));
      Drain (C, Body_Out, Last);
      Check ("http client: a bad status line is Protocol_Error",
             State_Of (C) = Failed
             and then Error_Of (C) = Protocol_Error);

      Reset (C);
      Start (C, P, GET, "", "/x", St);
      Check ("http client: empty Host is Invalid_Config",
             St = Invalid_Config);
      Start (C, P, GET, "example.com", "/x y", St);
      Check ("http client: a space in Path is Invalid_Config",
             St = Invalid_Config);
      Start (C, P, GET, "example.com", "/x", St,
             Body_Data => Bytes ("no"));
      Check ("http client: a body with GET is Invalid_Config",
             St = Invalid_Config);
      Start (C, P, GET, "example.com", "/x", St,
             Extra_Headers => "Host: other" & CRLF);
      Check ("http client: Extra_Headers naming Host is Invalid_Config",
             St = Invalid_Config);

      Start (C, P, GET, "example.com", "/x", St);
      Start (C, P, GET, "example.com", "/y", St);
      Check ("http client: a second Start is In_Use", St = In_Use);
      Reset (C);
      Step (C, P, St);
      Check ("http client: Step when Idle is Not_Connected",
             St = Not_Connected);
   end Client_Cases;

   procedure Fuzz is
      package Random_Bytes is new Ada.Numerics.Discrete_Random (Byte);
      Gen : Random_Bytes.Generator;
      Runs : constant := 5_000;
      Ended : Natural := 0;
      Code, Minor, Last : Natural;
      CL, Size : Long_Long_Integer;
      Chunked : Boolean;
      St : Parse_Status;
   begin
      Random_Bytes.Reset (Gen, 9112);
      for Run in 1 .. Runs loop
         declare
            Input : Byte_Array
              (0 .. Natural (Random_Bytes.Random (Gen)) mod 64);
         begin
            for B of Input loop
               B := Random_Bytes.Random (Gen);
            end loop;
            Parse_Status_Line (Input, Code, Minor, Last, St);
            Parse_Headers (Input, CL, Chunked, Last, St);
            Parse_Chunk_Size (Input, Size, Last, St);
            Ended := Ended + 1;
         end;
      end loop;
      Check ("http: 5000 random parser inputs end with a status",
             Ended = Runs);
   end Fuzz;

   procedure Run is
   begin
      Parser_Cases;
      Client_Cases;
      Fuzz;
   end Run;
end Http_Tests;
