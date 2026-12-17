--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.Resolvers is
   use type Keel.Time.Time;
   use type Keel.Time.Time_Span;

   procedure Send
     (R : in out Resolver; N : in out Backend_Handle'Class;
      Now : Keel.Time.Time; Stat : out Net_Status) is
   begin
      Sockets.Send_To (N, R.Socket, R.Query (0 .. R.Length - 1),
                       R.Server, DNS.Server_Port, Stat);
      R.Sent_At := Now;
      --  A full send buffer: try again on the next Poll
      R.Unsent := Stat = Would_Block;
      if Stat = Would_Block then
         Stat := Ok;
      end if;
   end Send;

   procedure Finish (R : in out Resolver; N : in out Backend_Handle'Class) is
      Ignored : Net_Status;
   begin
      Sockets.Close (N, R.Socket, Ignored);
      R.Busy := False;
   end Finish;

   procedure Start
     (R : in out Resolver; N : in out Backend_Handle'Class;
      Name : String; Server : IPv4_Address;
      Id : Interfaces.Unsigned_16; Local_Port : Port_Number;
      Rx, Tx : Buffer_Access;
      Now : Keel.Time.Time; Retry_Interval : Keel.Time.Time_Span;
      Tries : Positive;
      Stat : out Net_Status) is
   begin
      if R.Busy then
         Stat := In_Use;
         return;
      end if;
      DNS.Build_Query (Id, Name, R.Query, R.Length, Stat);
      if Stat /= Ok then
         return;
      end if;
      Sockets.Open_UDP (N, R.Socket, Local_Port, Rx, Tx, Stat);
      if Stat /= Ok then
         return;
      end if;
      R.Busy := True;
      R.Id := Id;
      R.Server := Server;
      R.Interval := Retry_Interval;
      R.Tries_Left := Tries - 1;
      Send (R, N, Now, Stat);
      if Stat /= Ok then
         Finish (R, N);
      end if;
   end Start;

   procedure Poll
     (R : in out Resolver; N : in out Backend_Handle'Class;
      Now : Keel.Time.Time; Address : out IPv4_Address;
      Stat : out Net_Status)
   is
      Message : Byte_Array (0 .. DNS.Max_Message - 1);
      Got : Natural;
      From : IPv4_Address;
      Port : Port_Number;
      TTL : Interfaces.Unsigned_32;
   begin
      Address := Any_Address;
      if not R.Busy then
         Stat := Not_Open;
         return;
      end if;
      --  Every datagram waiting: the first good answer ends the lookup
      loop
         Sockets.Receive_From (N, R.Socket, Message, Got, From, Port, Stat);
         exit when Stat /= Ok;
         if From = R.Server and then Port = DNS.Server_Port then
            DNS.Parse_Response (Message (0 .. Got - 1), R.Id, Address,
                                TTL, Stat);
            --  Protocol_Error: not an answer to this query; ignore it
            if Stat /= Protocol_Error then
               Finish (R, N);
               return;
            end if;
         end if;
      end loop;
      if Stat /= Would_Block then
         Finish (R, N);
         return;
      end if;
      if R.Unsent or else Now - R.Sent_At >= R.Interval then
         if not R.Unsent then
            if R.Tries_Left = 0 then
               Finish (R, N);
               Stat := Timeout;
               return;
            end if;
            R.Tries_Left := R.Tries_Left - 1;
         end if;
         Send (R, N, Now, Stat);
         if Stat /= Ok then
            Finish (R, N);
            return;
         end if;
      end if;
      Stat := Would_Block;
   end Poll;

   procedure Cancel (R : in out Resolver; N : in out Backend_Handle'Class) is
   begin
      if R.Busy then
         Finish (R, N);
      end if;
   end Cancel;
end Keel.Net.Resolvers;
