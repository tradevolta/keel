--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.DNS (experimental): the DNS messages a stub resolver needs,
--  RFC 1035, in SPARK and proved free of run-time errors. One question
--  for an IPv4 address (QTYPE A, QCLASS IN) with recursion desired,
--  and the first A record of the answer. Names in a response are
--  skipped, never followed, so a compression loop cannot trap the
--  parser. Keel.Net.Resolvers sends and retries the query over UDP.
with Interfaces; use Interfaces;

package Keel.Net.DNS
  with Pure, SPARK_Mode
is
   Server_Port : constant := 53;       --  RFC 1035 section 4.2.1
   Max_Message : constant := 512;      --  over UDP, section 4.2.1
   Max_Label   : constant := 63;       --  section 2.3.4
   Max_Name    : constant := 253;      --  dotted text; 255 on the wire

   --  A host name: labels of 1 .. 63 letters, digits, hyphens or
   --  underscores, joined by dots, no trailing dot
   function Valid_Name (Name : String) return Boolean
     with Post => (if Valid_Name'Result then Name'Length in 1 .. Max_Name);

   function Query_Length (Name : String) return Natural is
     (Name'Length + 18)
     with Pre => Name'Length <= Max_Name;

   --  Invalid_Config: not a valid name. No_Resources: Output is too
   --  small for Query_Length (Name).
   procedure Build_Query
     (Id : Unsigned_16; Name : String;
      Output : out Byte_Array; Length : out Natural; Stat : out Net_Status)
     with Post => Length <= Output'Length
                  and then (if Stat /= Ok then Length = 0);

   --  Ok and the first A record's address and TTL (seconds).
   --  Name_Not_Resolved: no such name (RCODE 3) or no A record.
   --  Io_Error: the server failed (another nonzero RCODE).
   --  Not_Supported: truncated (TC), which needs DNS over TCP.
   --  Protocol_Error: not a well-formed response to query Id.
   procedure Parse_Response
     (Input : Byte_Array; Id : Unsigned_16;
      Address : out IPv4_Address; TTL : out Unsigned_32;
      Stat : out Net_Status);
end Keel.Net.DNS;
