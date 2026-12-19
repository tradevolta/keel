--  SPDX-License-Identifier: Apache-2.0
--  Two lwIP stacks over an in-memory virtual Ethernet wire:
--  stack A is Keel.Net.LWIP, stack B is Keel.Net.LWIP_Peer (the same
--  code with renamed C symbols). ARP, IPv4, TCP connect, read, write
--  and close, UDP, backpressure, concurrent sockets, refused
--  connections, link down and up, and TLS over Keel.Net.LWIP.
with Ada.Command_Line;
with Ada.Streams;
with Ada.Streams.Stream_IO;
with GNAT.OS_Lib;       use GNAT.OS_Lib;
with Ada.Text_IO;       use Ada.Text_IO;
with Checks;            use Checks;
with Interfaces;        use Interfaces;
with Keel.Net;          use Keel.Net;
with Keel.Net.Backend;  use Keel.Net.Backend;
with Keel.Net.LWIP;
with Keel.Net.Link;
with Keel.Net.LWIP_Peer;
with Keel.Net.Sockets;  use Keel.Net.Sockets;
with Keel.Net.TCP_Streams;
with Keel.Net.TLS;
with Keel.Net.TLS_State;
with Host_Platform;
with TLS_Server;
with Keel.Time;
with Rig;               use Rig;
with Virtual_Wire;      use Virtual_Wire;

procedure Lwip_Host is
   use type Keel.Time.Time;
   use type Keel.Net.TLS_State.TLS_State;

   IP_A : constant IPv4_Address := [192, 168, 7, 1];
   IP_B : constant IPv4_Address := [192, 168, 7, 2];
   Cfg_A : constant Settings :=
     (Mode => Static, Address => IP_A, Netmask => [255, 255, 255, 0],
      Gateway => Any_Address, DNS => Any_Address);
   Cfg_B : constant Settings :=
     (Mode => Static, Address => IP_B, Netmask => [255, 255, 255, 0],
      Gateway => Any_Address, DNS => Any_Address);

   Now : Keel.Time.Time := 0;
   St  : Net_Status;

   procedure Step (N : Positive := 1) is
   begin
      for I in 1 .. N loop
         Now := Now + 10_000;  --  10 ms
         A.Poll (Now, St);
         B.Poll (Now, St);
      end loop;
   end Step;

   procedure Start is
   begin
      if A.Is_Open then
         A.Close (St);
      end if;
      if B.Is_Open then
         B.Close (St);
      end if;
      Reset;
      A.Open (Cfg_A, St);
      Check ("stack A opens", St = Ok);
      B.Open (Cfg_B, St);
      Check ("stack B opens", St = Ok);
      Step (2);
   end Start;

   function Pattern (Len : Natural; Seed : Natural) return Byte_Array is
     ([for I in 0 .. Len - 1 => Byte ((I * 7 + Seed * 13) mod 251)]);

   --  Send all of Data from NA/socket S on side A, polling meanwhile,
   --  and collect it on side B socket R (or the reverse).
   procedure Transfer
     (From_A : Boolean; S_A : in out TCP_Socket; S_B : in out TCP_Socket;
      Data : Byte_Array; Received : out Byte_Array; Got_All : out Boolean;
      Rounds : Positive := 400)
   is
      Sent_Total : Natural := 0;
      Recv_Total : Natural := 0;
      N : Natural;
      S : Net_Status;
      Buf : Byte_Array (0 .. 511);
   begin
      Received := [others => 0];
      for Round in 1 .. Rounds loop
         if Sent_Total < Data'Length then
            if From_A then
               Send (A, S_A, Data (Data'First + Sent_Total .. Data'Last),
                     N, S);
            else
               Send (B, S_B, Data (Data'First + Sent_Total .. Data'Last),
                     N, S);
            end if;
            if S = Ok then
               Sent_Total := Sent_Total + N;
            end if;
         end if;
         Step;
         loop
            if From_A then
               Receive (B, S_B, Buf, N, S);
            else
               Receive (A, S_A, Buf, N, S);
            end if;
            exit when S /= Ok or else N = 0;
            if Recv_Total + N <= Received'Length then
               Received (Received'First + Recv_Total ..
                         Received'First + Recv_Total + N - 1) :=
                 Buf (0 .. N - 1);
            end if;
            Recv_Total := Recv_Total + N;
         end loop;
         exit when Recv_Total >= Data'Length;
      end loop;
      Got_All := Recv_Total = Data'Length;
   end Transfer;

   --  Connect A socket CA to B listener CL on Port; True when both
   --  are Connected.
   procedure Connect_Pair
     (CL, CA : in out TCP_Socket; Port : Port_Number; Good : out Boolean)
   is
   begin
      Listen (B, CL, Port, St);
      Connect (A, CA, IP_B, Port, St);
      for I in 1 .. 100 loop
         Step;
         exit when State_Of (A, CA) = Connected
           and then State_Of (B, CL) = Connected;
      end loop;
      Good := State_Of (A, CA) = Connected
        and then State_Of (B, CL) = Connected;
   end Connect_Pair;

   type Buf_Refs is array (1 .. 4) of Backend.Buffer_Access;
   ARs : constant Buf_Refs :=
     [A_Rx1'Access, A_Rx2'Access, A_Rx3'Access, A_Rx4'Access];
   ATs : constant Buf_Refs :=
     [A_Tx1'Access, A_Tx2'Access, A_Tx3'Access, A_Tx4'Access];
   BRs : constant Buf_Refs :=
     [B_Rx1'Access, B_Rx2'Access, B_Rx3'Access, B_Rx4'Access];
   BTs : constant Buf_Refs :=
     [B_Tx1'Access, B_Tx2'Access, B_Tx3'Access, B_Tx4'Access];
   Good : Boolean;
   Msg : constant Byte_Array := Pattern (1000, 1);
   Got : Byte_Array (0 .. 999);
   Big : constant Byte_Array := Pattern (20_000, 2);
   Big_Got : Byte_Array (0 .. 19_999);
   N : Natural;
   DG : Byte_Array (0 .. 63);
   From : IPv4_Address;
   FPort : Port_Number;
begin
   --  1. Open, link state, a second open
   Start;
   Check ("A reports Address_Ready with its static address",
          A.Link_State_Of = Address_Ready and then A.Address_Of = IP_A);
   Check ("B reports Address_Ready with its static address",
          B.Link_State_Of = Address_Ready and then B.Address_Of = IP_B);
   A.Open (Cfg_A, St);
   Check ("opening an open stack is In_Use", St = In_Use);

   --  2. TCP connect through ARP
   Open_TCP (B, L1, B_Rx1'Access, B_Tx1'Access, St);
   Open_TCP (A, C1, A_Rx1'Access, A_Tx1'Access, St);
   Connect_Pair (L1, C1, 5000, Good);
   Check ("TCP connect A -> B completes (ARP + handshake)", Good);
   Check ("A sent ARP requests", Sent_Of_Type (Port_A, 16#0806#) > 0);
   Check ("B answered with ARP", Sent_Of_Type (Port_B, 16#0806#) > 0);
   Check ("IPv4 frames flowed both ways",
          Sent_Of_Type (Port_A, 16#0800#) > 0
          and then Sent_Of_Type (Port_B, 16#0800#) > 0);

   --  3. Data both ways
   Transfer (True, C1, L1, Msg, Got, Good);
   Check ("1000 bytes A -> B arrive intact", Good and then Got = Msg);
   Transfer (False, C1, L1, Pattern (1000, 3), Got, Good);
   Check ("1000 bytes B -> A arrive intact",
          Good and then Got = Pattern (1000, 3));

   --  4. Backpressure: 20 000 bytes through 2 KB socket buffers
   Transfer (True, C1, L1, Big, Big_Got, Good, Rounds => 3000);
   Check ("20 000 bytes A -> B through 2 KB buffers, intact",
          Good and then Big_Got = Big);

   --  5. Orderly close by A: B reads Connection_Closed
   Close (A, C1, St);
   for I in 1 .. 100 loop
      Step;
      Receive (B, L1, DG, N, St);
      exit when St = Connection_Closed;
   end loop;
   Check ("after A closes, B reads Connection_Closed", St = Connection_Closed);
   Close (B, L1, St);
   Step (5);

   --  6. UDP both ways
   Open_UDP (A, UA, 6000, U_A_Rx'Access, U_A_Tx'Access, St);
   Check ("UDP socket on A opens", St = Ok);
   Open_UDP (B, UB, 6001, U_B_Rx'Access, U_B_Tx'Access, St);
   Check ("UDP socket on B opens", St = Ok);
   Send_To (A, UA, Pattern (40, 4), IP_B, 6001, St);
   Check ("UDP datagram queued on A", St = Ok);
   Step (5);
   Receive_From (B, UB, DG, N, From, FPort, St);
   Check ("B receives the datagram from A:6000",
          St = Ok and then N = 40 and then DG (0 .. 39) = Pattern (40, 4)
          and then From = IP_A and then FPort = 6000);
   Send_To (B, UB, Pattern (20, 5), IP_A, 6000, St);
   Step (5);
   Receive_From (A, UA, DG, N, From, FPort, St);
   Check ("A receives the reply from B:6001",
          St = Ok and then N = 20 and then DG (0 .. 19) = Pattern (20, 5)
          and then From = IP_B and then FPort = 6001);
   Receive_From (A, UA, DG, N, From, FPort, St);
   Check ("no more datagrams: Would_Block", St = Would_Block);

   --  7. Connection refused: nobody listens on 7777
   Open_TCP (A, C1, A_Rx1'Access, A_Tx1'Access, St);
   Connect (A, C1, IP_B, 7777, St);
   for I in 1 .. 100 loop
      Step;
      exit when State_Of (A, C1) = Failed;
   end loop;
   Check ("connect to a closed port fails", State_Of (A, C1) = Failed);
   Receive (A, C1, DG, N, St);
   Check ("... with Connection_Refused", St = Connection_Refused);
   Close (A, C1, St);

   --  8. Three concurrent connections
   for I in 1 .. 3 loop
      Open_TCP (B, LS (I), BRs (I + 1), BTs (I + 1), St);
      Open_TCP (A, CS (I), ARs (I + 1), ATs (I + 1), St);
      Listen (B, LS (I), Port_Number (8000 + I), St);
      Connect (A, CS (I), IP_B, Port_Number (8000 + I), St);
   end loop;
   for R in 1 .. 100 loop
      Step;
   end loop;
   Good := True;
   for I in 1 .. 3 loop
      Good := Good and then State_Of (A, CS (I)) = Connected
        and then State_Of (B, LS (I)) = Connected;
   end loop;
   Check ("three concurrent TCP connections established", Good);
   for I in 1 .. 3 loop
      Transfer (True, CS (I), LS (I), Pattern (700, I), Got (0 .. 699), Good);
      Check ("concurrent connection" & I'Image & " carries its own data",
             Good and then Got (0 .. 699) = Pattern (700, I));
   end loop;

   --  9. Link down and up, with data afterwards
   Set_Up (Port_A, False);
   Set_Up (Port_B, False);
   Step (3);
   Check ("link down is reported by A", A.Link_State_Of = Link_Down);
   Set_Up (Port_A, True);
   Set_Up (Port_B, True);
   Step (3);
   Check ("link up again: Address_Ready", A.Link_State_Of = Address_Ready);
   Transfer (False, CS (2), LS (2), Pattern (500, 9), Got (0 .. 499), Good,
             Rounds => 1500);
   Check ("data flows again after link down/up",
          Good and then Got (0 .. 499) = Pattern (500, 9));

   --  10. Dropped frames are recovered by TCP retransmission
   Drop_Every (3);
   Transfer (True, CS (3), LS (3), Pattern (3000, 10),
             Big_Got (0 .. 2999), Good,
             Rounds => 3000);
   Check ("3000 bytes survive every 3rd frame being dropped ("
          & Dropped_Count'Image & " dropped)",
          Good and then Big_Got (0 .. 2999) = Pattern (3000, 10));
   Drop_Every (0);

   for I in 1 .. 3 loop
      Close (A, CS (I), St);
      Close (B, LS (I), St);
   end loop;
   Close (A, UA, St);
   Close (B, UB, St);
   Step (5);

   Check ("no lwIP assertion fired",
          Keel.Net.LWIP.Assert_Count = 0
          and then Keel.Net.LWIP_Peer.Assert_Count = 0);

   --  11. TLS 1.3: Keel.Net.TLS client on stack A, mbedTLS server on
   --  stack B, over the virtual wire.
   declare
      Tmp : constant String := "/tmp/keel_lwip_tls";
      Cmd_Ok : Boolean;
      CA : Byte_Array (0 .. 4095);
      CA_Len : Natural := 0;
      Sh : constant String_Access := Locate_Exec_On_Path ("sh");

      procedure Run_Cmd (Cmd : String; Result : out Boolean) is
         Args : Argument_List :=
           [1 => new String'("-c"), 2 => new String'(Cmd)];
      begin
         Result := Sh /= null
           and then Spawn (Sh.all, Args) = 0;
         Free (Args (1));
         Free (Args (2));
      end Run_Cmd;

      procedure Read_File (Path : String; Buf : out Byte_Array;
                           Len : out Natural) is
         use Ada.Streams;
         F : Ada.Streams.Stream_IO.File_Type;
         Raw : Stream_Element_Array
           (1 .. Stream_Element_Offset (Buf'Length));
         Last : Stream_Element_Offset;
      begin
         Buf := [others => 0];
         null;
         Ada.Streams.Stream_IO.Open (F, Ada.Streams.Stream_IO.In_File, Path);
         Ada.Streams.Stream_IO.Read (F, Raw, Last);
         Ada.Streams.Stream_IO.Close (F);
         Len := Natural (Last);
         for I in 1 .. Len loop
            Buf (Buf'First + I - 1) := Byte (Raw (Stream_Element_Offset (I)));
         end loop;
      end Read_File;

      L2 : TCP_Socket renames Rig.L1;
      N2 : Natural;
      S2 : Net_Status;
      Buf : Byte_Array (0 .. 2047);
      HS_Client, HS_Server : Boolean := False;
      HS : Net_Status;
      RC : Integer;
      Plain : constant Byte_Array := Pattern (300, 11);
      Reply : constant Byte_Array := Pattern (200, 12);
      Got_S : Byte_Array (0 .. 299);
      Got_C : Byte_Array (0 .. 199);
      Got_S_Len, Got_C_Len : Natural := 0;

      --  Move ciphertext between B's TCP socket and the server
      procedure Pump_Server is
         N : Natural;
         S : Net_Status;
         L : Natural;
      begin
         loop
            Receive (B, L2, Buf, N, S);
            exit when S /= Ok or else N = 0;
            RC := TLS_Server.Feed (Buf (0 .. N - 1));
         end loop;
         TLS_Server.Take (Buf, L);
         while L > 0 loop
            Send (B, L2, Buf (0 .. L - 1), N, S);
            exit when S /= Ok or else N < L;
            TLS_Server.Take (Buf, L);
         end loop;
      end Pump_Server;
   begin
      Run_Cmd
        ("mkdir -p " & Tmp
         & " && openssl req -x509 -newkey ec"
         & " -pkeyopt ec_paramgen_curve:prime256v1"
         & " -nodes -keyout " & Tmp & "/ca.key -out " & Tmp & "/ca.crt"
         & " -days 30 -subj '/CN=Keel lwIP Test CA' 2>/dev/null"
         & " && openssl req -newkey ec -pkeyopt ec_paramgen_curve:prime256v1"
         & " -nodes -keyout " & Tmp & "/server.key -out " & Tmp
         & "/server.csr -subj '/CN=localhost' 2>/dev/null"
         & " && openssl x509 -req -in " & Tmp & "/server.csr -CA " & Tmp
         & "/ca.crt -CAkey " & Tmp & "/ca.key -CAcreateserial -out " & Tmp
         & "/server.crt -days 30 2>/dev/null",
         Cmd_Ok);
      Check ("generate ephemeral ECDSA test certificate", Cmd_Ok);
      Read_File (Tmp & "/ca.crt", CA, CA_Len);

      Start;
      Open_TCP (B, L2, B_Rx1'Access, B_Tx1'Access, St);
      Listen (B, L2, 4433, St);
      Keel.Net.TCP_Streams.Open
        (Client_TCP, T_A_Rx'Access, T_A_Tx'Access, St);
      Keel.Net.TCP_Streams.Connect (Client_TCP, IP_B, 4433, St);
      for I in 1 .. 100 loop
         Step;
         exit when Keel.Net.TCP_Streams.State_Of (Client_TCP) = Connected;
      end loop;
      Check ("TCP connection for TLS established A -> B:4433",
             Keel.Net.TCP_Streams.State_Of (Client_TCP) = Connected);
      RC := TLS_Server.Init (Tmp & "/server.crt", Tmp & "/server.key");
      Check ("mbedTLS server initialized with its certificate", RC = 0);

      Keel.Net.TLS.Open
        (Client_TLS, "localhost", CA (0 .. CA_Len - 1),
         (Verify  => Keel.Net.TLS.Verify_Required,
          Entropy => Host_Platform.Host_Entropy'Access,
          Clock   => Host_Platform.Host_Clock'Access,
          others  => <>),
         St);
      Check ("TLS client session opens", St = Ok);
      for I in 1 .. 300 loop
         if not HS_Client then
            Keel.Net.TLS.Handshake (Client_TLS, HS);
            HS_Client := HS = Ok;
         end if;
         Step;
         Pump_Server;
         if not HS_Server then
            HS_Server := TLS_Server.Handshake = 0;
         end if;
         Pump_Server;
         exit when HS_Client and then HS_Server;
      end loop;
      Check ("TLS handshake completes on the client (CA verified)", HS_Client);
      Check ("TLS handshake completes on the server", HS_Server);
      Check ("TLS client is Connected",
             Keel.Net.TLS.State_Of (Client_TLS)
             = Keel.Net.TLS_State.Connected);

      --  Application data both ways
      declare
         Sent_Total : Natural := 0;
         SR : Integer;
      begin
         for I in 1 .. 300 loop
            if Sent_Total < Plain'Length then
               Keel.Net.TLS.Write
                 (Client_TLS, Plain (Sent_Total .. Plain'Last), N2, S2);
               if S2 = Ok then
                  Sent_Total := Sent_Total + N2;
               end if;
            end if;
            Step;
            Pump_Server;
            if Got_S_Len < Got_S'Length then
               SR := TLS_Server.Read
                 (Got_S (Got_S_Len .. Got_S'Last));
               if SR > 0 then
                  Got_S_Len := Got_S_Len + SR;
               end if;
            end if;
            exit when Got_S_Len >= Plain'Length;
         end loop;
         Check ("300 bytes of TLS application data reach the server intact",
                Got_S_Len = Plain'Length and then Got_S = Plain);

         RC := TLS_Server.Write (Reply);
         for I in 1 .. 300 loop
            Pump_Server;
            Step;
            if Got_C_Len < Got_C'Length then
               Keel.Net.TLS.Read (Client_TLS, Got_C (Got_C_Len .. Got_C'Last),
                                  N2, S2);
               if S2 = Ok then
                  Got_C_Len := Got_C_Len + N2;
               end if;
            end if;
            exit when Got_C_Len >= Reply'Length;
         end loop;
         Check ("200 bytes of TLS reply reach the client intact",
                RC = Reply'Length and then Got_C_Len = Reply'Length
                and then Got_C = Reply);
      end;
      Keel.Net.TLS.Close (Client_TLS, St);
      Keel.Net.TCP_Streams.Close (Client_TCP, St);
   end;

   --  12. DHCP: stack A asks, stack B is a one-lease server on UDP 67.
   --  ACD after the ACK needs several seconds of simulated time.
   declare
      Cfg_DHCP : constant Settings := Rig.Cfg_A_DHCP;
      Offered  : constant IPv4_Address := Rig.Lease;
      Server   : constant IPv4_Address := IP_B;
      DGram    : Byte_Array (0 .. 575) := [others => 0];
      Reply    : Byte_Array (0 .. 575) := [others => 0];
      DN, Last : Natural;
      From_IP  : IPv4_Address;
      From_Port : Port_Number;
      Saw_Discover, Saw_Request, Bound : Boolean := False;
      XID : Byte_Array (0 .. 3) := [others => 0];
      MAC : constant Keel.Net.Link.MAC_Address :=
        [16#02#, 0, 0, 0, 0, 16#0A#];

      procedure Put_Offer (Kind : Byte) is
         P : Natural := 0;
         procedure Put (V : Byte) is
         begin
            Reply (P) := V;
            P := P + 1;
         end Put;
      begin
         Reply := [others => 0];
         Put (2); Put (1); Put (6); Put (0);          --  BOOTREPLY
         Put (XID (0)); Put (XID (1)); Put (XID (2)); Put (XID (3));
         Put (0); Put (0); Put (16#80#); Put (0);     --  broadcast flag
         for I in 1 .. 4 loop Put (0); end loop;      --  ciaddr
         for I in 1 .. 4 loop Put (Offered (I)); end loop;
         for I in 1 .. 4 loop Put (Server (I)); end loop;
         for I in 1 .. 4 loop Put (0); end loop;      --  giaddr
         for I in 1 .. 6 loop Put (MAC (I)); end loop;
         for I in 1 .. 10 loop Put (0); end loop;
         for I in 1 .. 192 loop Put (0); end loop;    --  sname + file
         Put (99); Put (130); Put (83); Put (99);
         Put (53); Put (1); Put (Kind);               --  OFFER or ACK
         Put (54); Put (4);
         for I in 1 .. 4 loop Put (Server (I)); end loop;
         Put (51); Put (4); Put (0); Put (0); Put (16#0E#); Put (16#10#);
         Put (1); Put (4); Put (255); Put (255); Put (255); Put (0);
         Put (3); Put (4);
         for I in 1 .. 4 loop Put (Server (I)); end loop;
         Put (6); Put (4);
         for I in 1 .. 4 loop Put (Server (I)); end loop;
         Put (255);
         Last := P;
      end Put_Offer;

      procedure Serve is
      begin
         Receive_From (B, Rig.DHCP_S, DGram, DN, From_IP, From_Port, St);
         if St = Ok and then DN >= 240 and then DGram (0) = 1 then
            XID := DGram (4 .. 7);
            --  Option 53 follows the magic cookie at offset 236
            if DGram (236) = 99 and then DGram (239) = 99
              and then DGram (240) = 53
            then
               if DGram (242) = 1 then
                  Saw_Discover := True;
                  Put_Offer (2);
                  Send_To (B, Rig.DHCP_S, Reply (0 .. Last - 1),
                           [255, 255, 255, 255], 68, St);
               elsif DGram (242) = 3 then
                  Saw_Request := True;
                  Put_Offer (5);
                  Send_To (B, Rig.DHCP_S, Reply (0 .. Last - 1),
                           [255, 255, 255, 255], 68, St);
               end if;
            end if;
         end if;
      end Serve;
   begin
      A.Close (St);
      B.Close (St);
      Reset;
      B.Open (Cfg_B, St);
      Check ("DHCP: stack B opens with a static address", St = Ok);
      Open_UDP (B, Rig.DHCP_S, 67, Rig.DHCP_Rx'Access, Rig.DHCP_Tx'Access, St);
      Check ("DHCP: server socket binds UDP 67", St = Ok);
      A.Open (Cfg_DHCP, St);
      Check ("DHCP: stack A opens in DHCP mode", St = Ok);
      Check ("DHCP: A is not Address_Ready before a lease",
             A.Link_State_Of /= Address_Ready);

      for I in 1 .. 2_000 loop
         Now := Now + 10_000;
         A.Poll (Now, St);
         B.Poll (Now, St);
         Serve;
         if A.Link_State_Of = Address_Ready then
            Bound := True;
            exit;
         end if;
      end loop;
      Check ("DHCP: A saw a DISCOVER", Saw_Discover);
      Check ("DHCP: A saw a REQUEST", Saw_Request);
      Check ("DHCP: A becomes Address_Ready", Bound);
      Check ("DHCP: A takes the offered address", A.Address_Of = Offered);

      --  After the lease, TCP still works
      Open_TCP (B, L1, B_Rx1'Access, B_Tx1'Access, St);
      Open_TCP (A, C1, A_Rx1'Access, A_Tx1'Access, St);
      Listen (B, L1, 5001, St);
      Connect (A, C1, IP_B, 5001, St);
      Good := False;
      for I in 1 .. 200 loop
         Now := Now + 10_000;
         A.Poll (Now, St);
         B.Poll (Now, St);
         Serve;
         if State_Of (A, C1) = Connected
           and then State_Of (B, L1) = Connected
         then
            Good := True;
            exit;
         end if;
      end loop;
      Check ("DHCP: TCP connect after the lease", Good);
      Close (A, C1, St);
      Close (B, L1, St);
      Close (B, Rig.DHCP_S, St);
   end;

   A.Close (St);
   B.Close (St);
   Check ("both stacks close", St = Ok and then not A.Is_Open);

   Put_Line ("lwip_host:" & Passed'Image & " passed," & Failures'Image
             & " failed");
   if Failures > 0 then
      Ada.Command_Line.Set_Exit_Status (1);
   end if;
end Lwip_Host;
