--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.TLS + MQTT-over-TLS interop test against Eclipse Mosquitto
--  (design section 11, phase 2 exit criteria):
--    1. Unit checks for Keel.Net.TLS_State.
--    2. Valid TLS handshake with certificate verification
--       (Verify_Required) and full MQTT 3.1.1 QoS 0 & QoS 1 pub/sub
--       over TLS_Stream.
--    3. Rejection (Security_Error) of untrusted CA, wrong hostname,
--       expired certificate, and not-yet-valid certificate.
--    4. Verification that mbedTLS ran strictly out of the static
--       buffer pool (zero C heap).
with Ada.Command_Line;
with Ada.Real_Time;            use Ada.Real_Time;
with Ada.Streams.Stream_IO;
with Ada.Text_IO;              use Ada.Text_IO;
with GNAT.OS_Lib;              use GNAT.OS_Lib;
with Host_Platform;
with Interfaces;               use Interfaces;
with Keel.Net;                 use Keel.Net;
with Keel.Net.MQTT;            use Keel.Net.MQTT;
with Keel.Net.TLS;
with Keel.Net.TLS_State;
with Keel.Time;
with Socket_Streams;           use Socket_Streams;

procedure Tls_Interop is
   package TLS renames Keel.Net.TLS;
   package TS  renames Keel.Net.TLS_State;

   use type TLS.Session_State;

   Start          : constant Ada.Real_Time.Time := Clock;
   Passed, Failed : Natural := 0;

   function Now return Keel.Time.Time is
     (Keel.Time.Time (To_Duration (Clock - Start) * 1_000_000));

   procedure Check (Name : String; Pass : Boolean) is
   begin
      if Pass then
         Passed := Passed + 1;
         Put_Line ("ok:   " & Name);
      else
         Failed := Failed + 1;
         Put_Line ("FAIL: " & Name);
      end if;
   end Check;

   function Bytes (S : String) return Byte_Array is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for I in S'Range loop
         R (I - S'First) := Character'Pos (S (I));
      end loop;
      return R;
   end Bytes;

   procedure Read_File_Bytes
     (Path   : String;
      Buf    : out Byte_Array;
      Len    : out Natural;
      Result : out Boolean)
   is
      use Ada.Streams;
      F    : Ada.Streams.Stream_IO.File_Type;
      Raw  : Stream_Element_Array (1 .. Stream_Element_Offset (Buf'Length));
      Last : Stream_Element_Offset;
   begin
      Buf := [others => 0];
      Len := 0;
      Result := False;
      Ada.Streams.Stream_IO.Open (F, Ada.Streams.Stream_IO.In_File, Path);
      Ada.Streams.Stream_IO.Read (F, Raw, Last);
      Ada.Streams.Stream_IO.Close (F);
      Len := Natural (Last);
      for I in 1 .. Len loop
         Buf (Buf'First + I - 1) := Byte (Raw (Stream_Element_Offset (I)));
      end loop;
      Result := Len > 0;
   exception
      when others =>
         if Ada.Streams.Stream_IO.Is_Open (F) then
            Ada.Streams.Stream_IO.Close (F);
         end if;
         Result := False;
   end Read_File_Bytes;

   procedure Run_Cmd (Cmd : String; Result : out Boolean) is
      Sh   : constant String_Access := Locate_Exec_On_Path ("sh");
      Args : Argument_List :=
        [1 => new String'("-c"), 2 => new String'(Cmd)];
      Code : Integer;
   begin
      if Sh = null then
         Result := False;
         return;
      end if;
      Code := Spawn (Sh.all, Args);
      Free (Args (1));
      Free (Args (2));
      Result := Code = 0;
   end Run_Cmd;

   procedure Do_Handshake
     (S         : in out TLS.TLS_Stream;
      Timeout_S : Duration;
      Stat      : out Net_Status)
   is
      Deadline : constant Ada.Real_Time.Time :=
        Clock + To_Time_Span (Timeout_S);
   begin
      loop
         TLS.Handshake (S, Stat);
         exit when Stat /= Would_Block or else Clock > Deadline;
         delay 0.005;
      end loop;
      if Stat = Would_Block then
         Stat := Timeout;
      end if;
   end Do_Handshake;

   procedure Run_Unit_Tests is
      St  : TS.TLS_State := TS.Closed;
      Res : Net_Status;
   begin
      Check ("TLS_State: valid hostname", TS.Is_Valid_Hostname ("localhost"));
      Check ("TLS_State: empty hostname rejected",
             not TS.Is_Valid_Hostname (""));
      Check ("TLS_State: whitespace hostname rejected",
             not TS.Is_Valid_Hostname ("bad host"));
      Check ("TLS_State: Verify_Required needs CA and host",
             not TS.Is_Valid_Open_Config
               ("", TS.Verify_Required, 100, True, 0, 0)
             and then not TS.Is_Valid_Open_Config
               ("localhost", TS.Verify_Required, 0, True, 0, 0)
             and then TS.Is_Valid_Open_Config
               ("localhost", TS.Verify_Required, 100, True, 0, 0));
      Check ("TLS_State: client cert without key rejected",
             not TS.Is_Valid_Open_Config
               ("localhost", TS.Verify_Required, 100, True, 50, 0));
      TS.Transition_Open (St, TS.Shim_Ok, Res);
      Check ("TLS_State: Transition_Open -> Handshaking",
             Res = Ok and then St = TS.Handshaking);
      TS.Transition_Handshake (St, TS.Shim_Want_Read, Res);
      Check ("TLS_State: Transition_Handshake Want_Read -> Would_Block",
             Res = Would_Block and then St = TS.Handshaking);
      TS.Transition_Handshake (St, TS.Shim_Ok, Res);
      Check ("TLS_State: Transition_Handshake Ok -> Connected",
             Res = Ok and then St = TS.Connected);
      TS.Transition_Close (St);
      Check ("TLS_State: Transition_Close -> Closed", St = TS.Closed);
   end Run_Unit_Tests;

   Broker  : String_Access := Locate_Exec_On_Path ("mosquitto");
   OpenSSL : constant String_Access := Locate_Exec_On_Path ("openssl");
   Port    : constant Natural := Free_Port;
   P_Img   : constant String := Natural'Image (Port);
   Port_S  : constant String := P_Img (2 .. P_Img'Last);
   Tmp_Dir : constant String := "/tmp/keel-tls-interop-" & Port_S;
   Conf    : constant String := Tmp_Dir & "/mosquitto.conf";
   Pid     : Process_Id := Invalid_Pid;

   CA_Buf       : Byte_Array (1 .. 8_192);
   CA_Len       : Natural := 0;
   Other_CA_Buf : Byte_Array (1 .. 8_192);
   Other_CA_Len : Natural := 0;
   Cmd_Ok       : Boolean := False;

   --  Caller-supplied static buffer pool (proves Init_Pool + zero C heap)
   Static_Pool : aliased Byte_Array := [1 .. 128 * 1024 => 0];
   Pool_Stat   : Net_Status;

   Sub_Tcp : aliased Socket_Stream;
   Pub_Tcp : aliased Socket_Stream;
   Sub_Tls : TLS.TLS_Stream (Sub_Tcp'Access);
   Pub_Tls : TLS.TLS_Stream (Pub_Tcp'Access);
   Sub     : Client (V_3_1_1, 512, 512, 4);
   Pub     : Client (V_3_1_1, 512, 512, 4);

   Got_QoS0, Got_QoS1 : Boolean := False;

   function Both_Connected return Boolean is
     (State_Of (Sub) = Connected and then State_Of (Pub) = Connected);
   function Sub_Granted return Boolean is
     (Request_Of (Sub) = Granted_At_Least_Once);
   function Both_Delivered return Boolean is
      TF, TL, PF, PL : Natural;
      Found          : Boolean;
   begin
      Next (Sub, TF, TL, PF, PL, Found);
      if Found then
         if Text_Of (Sub, TF, TL) = "keel/tls/temp" then
            if Text_Of (Sub, PF, PL) = "23.4"
              and then Level_Of (Sub) = At_Most_Once
            then
               Got_QoS0 := True;
            elsif Text_Of (Sub, PF, PL) = "24.1"
              and then Level_Of (Sub) = At_Least_Once
            then
               Got_QoS1 := True;
            end if;
         end if;
         Release (Sub);
      end if;
      return Got_QoS0 and then Got_QoS1 and then Pending_Of (Pub) = 0;
   end Both_Delivered;

   generic
      with function Until_True return Boolean;
   procedure Run_Both (Seconds : Duration; Result : out Boolean);

   procedure Run_Both (Seconds : Duration; Result : out Boolean) is
      Deadline : constant Ada.Real_Time.Time := Clock + To_Time_Span (Seconds);
      S1, S2   : Net_Status;
   begin
      loop
         Step (Sub, Sub_Tls, Now, S1);
         Step (Pub, Pub_Tls, Now, S2);
         Result := Until_True;
         exit when Result or else Clock > Deadline;
         delay 0.01;
      end loop;
   end Run_Both;

   procedure Wait_Connected is new Run_Both (Both_Connected);
   procedure Wait_Granted   is new Run_Both (Sub_Granted);
   procedure Wait_Delivered is new Run_Both (Both_Delivered);

   procedure Check_Reject
     (Label   : String;
      Host    : String;
      CA_Data : Byte_Array;
      Clk     : TLS.Clock_Source)
   is
      T   : aliased Socket_Stream;
      S   : TLS.TLS_Stream (T'Access);
      Cfg : constant TLS.TLS_Settings :=
        (Verify  => TLS.Verify_Required,
         Entropy => Host_Platform.Host_Entropy'Access,
         Clock   => Clk,
         others  => <>);
      St  : Net_Status;
      Con : Boolean;
      Cls : Net_Status;
   begin
      Connect (T, Port, Con);
      if not Con then
         Check (Label & " (TCP connect)", False);
         return;
      end if;
      TLS.Open (S, Host, CA_Data, Cfg, St);
      if St /= Ok then
         Check (Label & " (TLS Open)", False);
         Close (T);
         return;
      end if;
      Do_Handshake (S, 5.0, St);
      Check (Label,
             St = Security_Error
             and then TLS.State_Of (S) = TLS.Failed
             and then TLS.Verify_Flags_Of (S) /= 0);
      TLS.Close (S, Cls);
      Close (T);
   end Check_Reject;

   St        : Net_Status;
   Done      : Boolean;
   Cur_B     : Natural;
   Peak_B    : Natural;
   Cfg_Valid : constant TLS.TLS_Settings :=
     (Verify  => TLS.Verify_Required,
      Entropy => Host_Platform.Host_Entropy'Access,
      Clock   => Host_Platform.Host_Clock'Access,
      others  => <>);
begin
   Run_Unit_Tests;

   TLS.Init_Pool (Static_Pool'Access, Pool_Stat);
   Check ("TLS.Init_Pool (128 KB static pool)", Pool_Stat = Ok);

   if Broker = null and then Is_Executable_File ("/usr/sbin/mosquitto") then
      Broker := new String'("/usr/sbin/mosquitto");
   end if;
   if Broker = null or else OpenSSL = null then
      Put_Line ("SKIPPED: mosquitto or openssl not available");
      if Failed /= 0 then
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      end if;
      return;
   end if;

   Run_Cmd
     ("mkdir -p " & Tmp_Dir
      & " && openssl req -x509 -newkey ec"
      & " -pkeyopt ec_paramgen_curve:prime256v1"
      & " -nodes -keyout " & Tmp_Dir & "/ca.key -out " & Tmp_Dir & "/ca.crt"
      & " -days 365 -subj '/CN=Keel Test CA' 2>/dev/null"
      & " && openssl req -x509 -newkey ec"
      & " -pkeyopt ec_paramgen_curve:prime256v1"
      & " -nodes -keyout " & Tmp_Dir & "/other_ca.key -out "
      & Tmp_Dir & "/other_ca.crt -days 365"
      & " -subj '/CN=Untrusted CA' 2>/dev/null"
      & " && openssl req -newkey ec"
      & " -pkeyopt ec_paramgen_curve:prime256v1"
      & " -nodes -keyout " & Tmp_Dir & "/server.key -out "
      & Tmp_Dir & "/server.csr -subj '/CN=localhost' 2>/dev/null"
      & " && echo 'subjectAltName=DNS:localhost,IP:127.0.0.1' > "
      & Tmp_Dir & "/ext.cnf"
      & " && openssl x509 -req -in " & Tmp_Dir & "/server.csr"
      & " -CA " & Tmp_Dir & "/ca.crt -CAkey " & Tmp_Dir & "/ca.key"
      & " -CAcreateserial -out " & Tmp_Dir & "/server.crt -days 365"
      & " -extfile " & Tmp_Dir & "/ext.cnf 2>/dev/null",
      Cmd_Ok);
   Check ("generate ephemeral ECDSA test PKI", Cmd_Ok);
   if not Cmd_Ok then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;

   Read_File_Bytes (Tmp_Dir & "/ca.crt", CA_Buf, CA_Len, Cmd_Ok);
   Check ("read test CA cert", Cmd_Ok);
   Read_File_Bytes
     (Tmp_Dir & "/other_ca.crt", Other_CA_Buf, Other_CA_Len, Cmd_Ok);
   Check ("read untrusted CA cert", Cmd_Ok);

   declare
      F : File_Type;
   begin
      Create (F, Out_File, Conf);
      Put_Line (F, "listener " & Port_S & " 127.0.0.1");
      Put_Line (F, "allow_anonymous true");
      Put_Line (F, "cafile " & Tmp_Dir & "/ca.crt");
      Put_Line (F, "certfile " & Tmp_Dir & "/server.crt");
      Put_Line (F, "keyfile " & Tmp_Dir & "/server.key");
      Close (F);
   end;

   declare
      Args : Argument_List :=
        [1 => new String'("-c"), 2 => new String'(Conf)];
   begin
      Pid := Non_Blocking_Spawn (Broker.all, Args);
      Free (Args (1));
      Free (Args (2));
   end;

   for Attempt in 1 .. 60 loop
      Connect (Sub_Tcp, Port, Done);
      exit when Done;
      delay 0.05;
   end loop;
   Check ("mosquitto TLS broker listening", Done);

   if Done then
      TLS.Open (Sub_Tls, "localhost", CA_Buf (1 .. CA_Len), Cfg_Valid, St);
      Check ("Sub TLS.Open", St = Ok);
      Do_Handshake (Sub_Tls, 5.0, St);
      Check ("Sub TLS.Handshake (Verify_Required, ECDSA)",
             St = Ok
             and then TLS.State_Of (Sub_Tls) = TLS.Connected
             and then TLS.Verify_Flags_Of (Sub_Tls) = 0);

      Connect (Pub_Tcp, Port, Done);
      Check ("Pub TCP connect", Done);
      TLS.Open (Pub_Tls, "localhost", CA_Buf (1 .. CA_Len), Cfg_Valid, St);
      Check ("Pub TLS.Open", St = Ok);
      Do_Handshake (Pub_Tls, 5.0, St);
      Check ("Pub TLS.Handshake (Verify_Required, ECDSA)",
             St = Ok
             and then TLS.State_Of (Pub_Tls) = TLS.Connected
             and then TLS.Verify_Flags_Of (Pub_Tls) = 0);

      Connect (Sub, Sub_Tls, "keel-tls-sub",
               (Keep_Alive_S => 10, Clean_Start => True), Now, St);
      Check ("MQTT CONNECT over TLS (sub)", St = Ok);
      Connect (Pub, Pub_Tls, "keel-tls-pub",
               (Keep_Alive_S => 10, Clean_Start => True), Now, St);
      Check ("MQTT CONNECT over TLS (pub)", St = Ok);

      Wait_Connected (5.0, Done);
      Check ("MQTT both CONNACK over TLS", Done);

      Subscribe (Sub, Sub_Tls, "keel/tls/#", At_Least_Once, Now, St);
      Check ("MQTT SUBSCRIBE over TLS", St = Ok);
      Wait_Granted (5.0, Done);
      Check ("MQTT SUBACK granted QoS 1 over TLS", Done);

      Publish (Pub, Pub_Tls, "keel/tls/temp", Bytes ("23.4"),
               At_Most_Once, False, Now, St);
      Check ("MQTT PUBLISH QoS 0 over TLS", St = Ok);
      Publish (Pub, Pub_Tls, "keel/tls/temp", Bytes ("24.1"),
               At_Least_Once, False, Now, St);
      Check ("MQTT PUBLISH QoS 1 over TLS", St = Ok);

      Wait_Delivered (5.0, Done);
      Check ("MQTT QoS 0 + QoS 1 delivered over TLS", Done);

      Disconnect (Pub, Pub_Tls, Now, St);
      Disconnect (Sub, Sub_Tls, Now, St);
      TLS.Close (Pub_Tls, St);
      TLS.Close (Sub_Tls, St);
      Close (Pub_Tcp);
      Close (Sub_Tcp);

      Check_Reject ("reject untrusted CA",
                    "localhost",
                    Other_CA_Buf (1 .. Other_CA_Len),
                    Host_Platform.Host_Clock'Access);
      Check_Reject ("reject wrong hostname",
                    "wrong.example.test",
                    CA_Buf (1 .. CA_Len),
                    Host_Platform.Host_Clock'Access);
      Check_Reject ("reject expired certificate (Future_Clock)",
                    "localhost",
                    CA_Buf (1 .. CA_Len),
                    Host_Platform.Future_Clock'Access);
      Check_Reject ("reject not-yet-valid certificate (Past_Clock)",
                    "localhost",
                    CA_Buf (1 .. CA_Len),
                    Host_Platform.Past_Clock'Access);

      TLS.Pool_Usage (Cur_B, Peak_B);
      Put_Line ("info: static pool cur=" & Natural'Image (Cur_B)
                & " bytes, peak=" & Natural'Image (Peak_B) & " bytes");
      Check ("static buffer pool used (Peak > 0, <= 128 KB)",
             Peak_B > 0 and then Peak_B <= Static_Pool'Length);
   end if;

   if Pid /= Invalid_Pid then
      Kill (Pid, Hard_Kill => False);
      delay 0.1;
      Kill (Pid, Hard_Kill => True);
   end if;
   Run_Cmd ("rm -rf " & Tmp_Dir, Cmd_Ok);

   Put_Line ("tls_interop:" & Natural'Image (Passed) & " passed,"
             & Natural'Image (Failed) & " failed");
   if Failed /= 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Tls_Interop;
