--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.DNS messages (RFC 1035) and Keel.Net.Resolvers on the fake
with Interfaces;          use Interfaces;
with Keel.Time;
with Keel.Net;            use Keel.Net;
with Keel.Net.DNS;        use Keel.Net.DNS;
with Keel.Net.Resolvers;  use Keel.Net.Resolvers;
with Keel.Net.Fake;       use Keel.Net.Fake;
with Keel.Net.Backend;
with Checks;              use Checks;

package body Dns_Tests is

   Rx : aliased Byte_Array := [0 .. 1023 => 0];
   Tx : aliased Byte_Array := [0 .. 511 => 0];

   Server : constant IPv4_Address := [192, 168, 1, 1];
   Me : constant Settings :=
     (Mode => Static, Address => [192, 168, 1, 20],
      Netmask => [255, 255, 255, 0], Gateway => [192, 168, 1, 1],
      DNS => Server);

   function Bytes (S : String) return Byte_Array is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for I in S'Range loop
         R (I - S'First) := Character'Pos (S (I));
      end loop;
      return R;
   end Bytes;

   Query : constant Byte_Array :=
     [16#12#, 16#34#, 16#01#, 0, 0, 1, 0, 0, 0, 0, 0, 0]
     & [7] & Bytes ("example") & [3] & Bytes ("com") & [0, 0, 1, 0, 1];

   --  A CNAME (skipped) then an A record, both named by pointers to
   --  the question (offset 12), as section 4.1.4 compresses them
   Answer : constant Byte_Array :=
     [16#12#, 16#34#, 16#81#, 16#80#, 0, 1, 0, 2, 0, 0, 0, 0]
     & Query (12 .. Query'Last)
     & [16#C0#, 12, 0, 5, 0, 1, 0, 0, 1, 16#2C#, 0, 2, 16#C0#, 12]
     & [16#C0#, 12, 0, 1, 0, 1, 0, 0, 16#0E#, 16#10#, 0, 4,
        93, 184, 216, 34];

   procedure Messages is
      Output : Byte_Array (0 .. 99);
      Small : Byte_Array (0 .. 20);
      Length : Natural;
      St : Net_Status;
      A : IPv4_Address;
      TTL : Unsigned_32;
      Bad : Byte_Array := Answer;
   begin
      Build_Query (16#1234#, "example.com", Output, Length, St);
      Check ("dns: query for example.com", St = Ok and then Length = 29
             and then Output (0 .. Length - 1) = Query);
      Build_Query (1, "example.com", Small, Length, St);
      Check ("dns: too small an output is No_Resources",
             St = No_Resources and then Length = 0);
      Check ("dns: names",
             Valid_Name ("a") and then Valid_Name ("mqtt.local")
             and then Valid_Name ([1 .. 63 => 'x'])
             and then not Valid_Name ("")
             and then not Valid_Name ("a..b")
             and then not Valid_Name (".a")
             and then not Valid_Name ("a.")
             and then not Valid_Name ("a b")
             and then not Valid_Name ([1 .. 64 => 'x'])
             and then not Valid_Name ([1 .. 254 => 'x']));
      Build_Query (1, "a..b", Output, Length, St);
      Check ("dns: a bad name is Invalid_Config", St = Invalid_Config);

      Parse_Response (Answer, 16#1234#, A, TTL, St);
      Check ("dns: the A record after a CNAME",
             St = Ok and then A = [93, 184, 216, 34] and then TTL = 3600);
      Parse_Response (Answer, 16#1235#, A, TTL, St);
      Check ("dns: another Id is Protocol_Error", St = Protocol_Error);
      Parse_Response (Answer (0 .. Answer'Last - 1), 16#1234#, A, TTL, St);
      Check ("dns: cut short is Protocol_Error", St = Protocol_Error);
      Parse_Response (Query, 16#1234#, A, TTL, St);
      Check ("dns: a query is not a response", St = Protocol_Error);
      Bad (3) := 16#83#;
      Parse_Response (Bad, 16#1234#, A, TTL, St);
      Check ("dns: RCODE 3 is Name_Not_Resolved", St = Name_Not_Resolved);
      Bad (3) := 16#82#;
      Parse_Response (Bad, 16#1234#, A, TTL, St);
      Check ("dns: RCODE 2 is Io_Error", St = Io_Error);
      Bad := Answer;
      Bad (2) := 16#83#;
      Parse_Response (Bad, 16#1234#, A, TTL, St);
      Check ("dns: TC is Not_Supported", St = Not_Supported);
      Bad := Answer;
      Bad (12) := 16#47#;
      Parse_Response (Bad, 16#1234#, A, TTL, St);
      Check ("dns: a reserved label type is Protocol_Error",
             St = Protocol_Error);
      Bad := Answer;
      Bad (7) := 1;
      Parse_Response (Bad (0 .. Bad'Last - 16), 16#1234#, A, TTL, St);
      Check ("dns: only a CNAME is Name_Not_Resolved",
             St = Name_Not_Resolved);
      Parse_Response (Answer (0 .. 5), 16#1234#, A, TTL, St);
      Check ("dns: a short header is Protocol_Error", St = Protocol_Error);
   end Messages;

   procedure Lookups is
      N : Network;
      R : Resolver;
      St : Net_Status;
      A : IPv4_Address;
      Buf : Byte_Array (0 .. 511);
      Got : Natural;
      To : IPv4_Address;
      Port : Port_Number;
      Interval : constant Keel.Time.Time_Span := Keel.Time.Milliseconds (500);
      Slot : constant Keel.Net.Backend.Valid_Slot := 1;
      use type Keel.Time.Time;
   begin
      Open (N, Me, St);
      Start (R, N, "example.com", Settings_Of (N).DNS, 16#1234#, 40_000,
             Rx'Access, Tx'Access, 0, Interval, 2, St);
      Check ("resolver: started", St = Ok and then Is_Busy (R));
      Poll (N, 0, St);
      Peer_Take_Datagram (N, Slot, Buf, Got, To, Port);
      Check ("resolver: the query goes to the server's port 53",
             Got = 29 and then Buf (0 .. 28) = Query
             and then To = Server and then Port = 53
             and then Local_Port_Of (N, Slot) = 40_000);
      Poll (R, N, 1_000, A, St);
      Check ("resolver: waiting", St = Would_Block);
      Peer_Send_Datagram (N, Slot, Answer, [10, 0, 0, 1], 53);
      Peer_Send_Datagram (N, Slot, Answer, Server, 53);
      Poll (N, 2_000, St);
      Poll (R, N, 2_000, A, St);
      Check ("resolver: an answer from elsewhere is ignored; the server's"
             & " is taken", St = Ok and then A = [93, 184, 216, 34]
             and then not Is_Busy (R));
      Poll (R, N, 3_000, A, St);
      Check ("resolver: idle is Not_Open", St = Not_Open);

      Start (R, N, "example.com", Server, 16#1234#, 40_000,
             Rx'Access, Tx'Access, 0, Interval, 2, St);
      Poll (N, 0, St);
      Peer_Take_Datagram (N, Slot, Buf, Got, To, Port);
      Poll (R, N, 499_999, A, St);
      Check ("resolver: no retry before the interval", St = Would_Block);
      Poll (R, N, 500_000, A, St);
      Poll (N, 500_000, St);
      Peer_Take_Datagram (N, Slot, Buf, Got, To, Port);
      Check ("resolver: the second try", St = Ok and then Got = 29);
      Poll (R, N, 1_000_000, A, St);
      Check ("resolver: Timeout after the last try",
             St = Timeout and then not Is_Busy (R));

      Start (R, N, "a..b", Server, 1, 40_000, Rx'Access, Tx'Access,
             0, Interval, 1, St);
      Check ("resolver: a bad name is Invalid_Config",
             St = Invalid_Config and then not Is_Busy (R));
   end Lookups;

   procedure Run is
   begin
      Messages;
      Lookups;
   end Run;
end Dns_Tests;
