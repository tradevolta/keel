--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.Resolvers (experimental): look a host name up over UDP,
--  without blocking. Start sends the query (Keel.Net.DNS) to the
--  server's port 53; Poll checks for the answer and sends again after
--  each Retry_Interval, Tries times in all. The caller chooses the
--  query Id (it should be random, RFC 5452 section 9.2), the local
--  port, the retry interval and the tries, and owns the socket's
--  buffers. Only an answer from the server's port 53 carrying the Id
--  is taken.
with Interfaces;
with Keel.Time;
with Keel.Net.Backend; use Keel.Net.Backend;
with Keel.Net.DNS;
with Keel.Net.Sockets;

package Keel.Net.Resolvers is
   use type Keel.Time.Time;
   use type Keel.Time.Time_Span;

   type Resolver is limited private;

   function Is_Busy (R : Resolver) return Boolean;

   --  In_Use: a lookup is already under way. Otherwise the status of
   --  building the query (Keel.Net.DNS.Build_Query), opening the UDP
   --  socket or sending.
   procedure Start
     (R : in out Resolver; N : in out Backend_Handle'Class;
      Name : String; Server : IPv4_Address;
      Id : Interfaces.Unsigned_16; Local_Port : Port_Number;
      Rx, Tx : Buffer_Access;
      Now : Keel.Time.Time; Retry_Interval : Keel.Time.Time_Span;
      Tries : Positive;
      Stat : out Net_Status)
     with Pre => Now <= Keel.Time.Max_Clock and then Retry_Interval > 0;

   --  Would_Block while waiting. Then once: Ok and the address,
   --  Name_Not_Resolved, Timeout after the last try, or another
   --  error; the socket is closed and the resolver is free again.
   --  Not_Open when no lookup is under way.
   procedure Poll
     (R : in out Resolver; N : in out Backend_Handle'Class;
      Now : Keel.Time.Time; Address : out IPv4_Address;
      Stat : out Net_Status)
     with Pre => Now <= Keel.Time.Max_Clock;

   --  Stop a lookup and close its socket
   procedure Cancel (R : in out Resolver; N : in out Backend_Handle'Class);

private
   Max_Query : constant := Keel.Net.DNS.Max_Name + 18;

   type Resolver is limited record
      Busy       : Boolean := False;
      Unsent     : Boolean := False;
      Socket     : Sockets.UDP_Socket;
      Query      : Byte_Array (0 .. Max_Query - 1) := [others => 0];
      Length     : Natural := 0;
      Id         : Interfaces.Unsigned_16 := 0;
      Server     : IPv4_Address := Any_Address;
      Sent_At    : Keel.Time.Time := 0;
      Interval   : Keel.Time.Time_Span := 1;
      Tries_Left : Natural := 0;
   end record;

   function Is_Busy (R : Resolver) return Boolean is (R.Busy);
end Keel.Net.Resolvers;
