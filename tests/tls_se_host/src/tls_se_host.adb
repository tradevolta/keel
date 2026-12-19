--  SPDX-License-Identifier: Apache-2.0
--  Host test: TLS client authentication where CertificateVerify is
--  signed by a secure-element model. The software client key is never
--  passed to Keel.Net.TLS.Open. A refusing model must fail the
--  handshake. Existing Mosquitto certificate-rejection coverage stays
--  in tls_interop.
with Ada.Command_Line;
with Ada.Real_Time;         use Ada.Real_Time;
with Ada.Streams.Stream_IO;
with Ada.Text_IO;           use Ada.Text_IO;
with GNAT.OS_Lib;           use GNAT.OS_Lib;
with Host_Platform;
with Interfaces;            use Interfaces;
with Keel.Net;              use Keel.Net;
with Keel.Net.TLS;
with Socket_Streams;        use Socket_Streams;

procedure Tls_Se_Host is
   package TLS renames Keel.Net.TLS;
   use type TLS.Session_State;

   Passed, Failed : Natural := 0;
   Sign_Count     : Natural := 0;
   Refuse_Sign    : Boolean := False;
   Tmp_Dir        : GNAT.OS_Lib.String_Access;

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

   procedure Write_File_Bytes
     (Path : String; Data : Byte_Array; Result : out Boolean)
   is
      use Ada.Streams;
      F   : Ada.Streams.Stream_IO.File_Type;
      Raw : Stream_Element_Array (1 .. Stream_Element_Offset (Data'Length));
   begin
      for I in Data'Range loop
         Raw (Stream_Element_Offset (I - Data'First + 1)) :=
           Stream_Element (Data (I));
      end loop;
      Ada.Streams.Stream_IO.Create (F, Ada.Streams.Stream_IO.Out_File, Path);
      Ada.Streams.Stream_IO.Write (F, Raw);
      Ada.Streams.Stream_IO.Close (F);
      Result := True;
   exception
      when others =>
         if Ada.Streams.Stream_IO.Is_Open (F) then
            Ada.Streams.Stream_IO.Close (F);
         end if;
         Result := False;
   end Write_File_Bytes;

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

   --  Convert an ECDSA DER signature (SEQUENCE of two INTEGERs) to
   --  64-byte R||S, matching ATECC608B Sign output.
   function Der_To_Raw (Der : Byte_Array; Len : Natural; Raw : out Byte_Array)
     return Boolean
   is
      I : Natural := 1;

      function At_Pos (N : Natural) return Byte is
        (Der (Der'First + N - 1));

      function Read_Int (Dest : Natural) return Boolean is
         L, Orig, Src, Pad : Natural;
      begin
         if I > Len or else At_Pos (I) /= 16#02# then
            return False;
         end if;
         I := I + 1;
         if I > Len then
            return False;
         end if;
         L := Natural (At_Pos (I));
         Orig := L;
         I := I + 1;
         if L = 0 or else I + L - 1 > Len then
            return False;
         end if;
         Src := I;
         while L > 32 and then At_Pos (Src) = 0 loop
            Src := Src + 1;
            L := L - 1;
         end loop;
         if L > 32 then
            return False;
         end if;
         Pad := 32 - L;
         for K in 0 .. Pad - 1 loop
            Raw (Dest + K) := 0;
         end loop;
         for K in 0 .. L - 1 loop
            Raw (Dest + Pad + K) := At_Pos (Src + K);
         end loop;
         I := I + Orig;
         return True;
      end Read_Int;
   begin
      Raw := [others => 0];
      if Len < 8 or else At_Pos (1) /= 16#30# or else At_Pos (2) >= 16#80#
      then
         return False;
      end if;
      I := 3;
      return Read_Int (Raw'First) and then Read_Int (Raw'First + 32);
   end Der_To_Raw;

   procedure Model_Sign
     (Slot : Natural; Digest : Byte_Array; Signature : out Byte_Array;
      Stat : out Net_Status)
   is
      pragma Unreferenced (Slot);
      Wrote, Signed, Read_Ok, Conv_Ok : Boolean;
      Der : Byte_Array (1 .. 80);
      Der_Len : Natural;
   begin
      Signature := [others => 0];
      Sign_Count := Sign_Count + 1;
      if Refuse_Sign then
         Stat := Io_Error;
         return;
      end if;
      Write_File_Bytes (Tmp_Dir.all & "/digest.bin", Digest, Wrote);
      if not Wrote then
         Stat := Io_Error;
         return;
      end if;
      Run_Cmd
        ("openssl pkeyutl -sign -inkey " & Tmp_Dir.all & "/client.key"
         & " -in " & Tmp_Dir.all & "/digest.bin -out "
         & Tmp_Dir.all & "/sig.der",
         Signed);
      if not Signed then
         Stat := Io_Error;
         return;
      end if;
      Read_File_Bytes (Tmp_Dir.all & "/sig.der", Der, Der_Len, Read_Ok);
      if not Read_Ok then
         Stat := Io_Error;
         return;
      end if;
      Conv_Ok := Der_To_Raw (Der, Der_Len, Signature);
      Stat := (if Conv_Ok then Ok else Io_Error);
   end Model_Sign;

   procedure Do_Handshake
     (S : in out TLS.TLS_Stream; Timeout_S : Duration; Stat : out Net_Status)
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

   Broker  : String_Access := Locate_Exec_On_Path ("mosquitto");
   OpenSSL : constant String_Access := Locate_Exec_On_Path ("openssl");
   Port    : constant Natural := Free_Port;
   P_Img   : constant String := Natural'Image (Port);
   Port_S  : constant String := P_Img (2 .. P_Img'Last);
   Conf    : String_Access;
   Pid     : Process_Id := Invalid_Pid;

   CA_Buf     : Byte_Array (1 .. 8_192);
   CA_Len     : Natural := 0;
   Cert_Buf   : Byte_Array (1 .. 8_192);
   Cert_Len   : Natural := 0;
   Cmd_Ok     : Boolean := False;
   Static_Pool : aliased Byte_Array := [1 .. 128 * 1024 => 0];
   Pool_Stat  : Net_Status;
   St, Cls    : Net_Status;
   Done       : Boolean;
   Tcp        : aliased Socket_Stream;
   Session    : TLS.TLS_Stream (Tcp'Access);
   Refuse_Tcp : aliased Socket_Stream;
   Refuse_Ses : TLS.TLS_Stream (Refuse_Tcp'Access);
   Key_Tcp    : aliased Socket_Stream;
   Key_Ses    : TLS.TLS_Stream (Key_Tcp'Access);
   Cfg        : constant TLS.TLS_Settings :=
     (Verify         => TLS.Verify_Required,
      Entropy        => Host_Platform.Host_Entropy'Access,
      Clock          => Host_Platform.Host_Clock'Access,
      Secure_Element => True,
      Secure_Slot    => 2);
begin
   TLS.Init_Pool (Static_Pool'Access, Pool_Stat);
   Check ("TLS.Init_Pool", Pool_Stat = Ok);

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

   Tmp_Dir := new String'("/tmp/keel-tls-se-" & Port_S);
   Conf := new String'(Tmp_Dir.all & "/mosquitto.conf");

   Run_Cmd
     ("mkdir -p " & Tmp_Dir.all
      & " && openssl req -x509 -newkey ec"
      & " -pkeyopt ec_paramgen_curve:prime256v1"
      & " -nodes -keyout " & Tmp_Dir.all & "/ca.key -out "
      & Tmp_Dir.all & "/ca.crt -days 365 -subj '/CN=Keel SE CA' 2>/dev/null"
      & " && openssl req -newkey ec"
      & " -pkeyopt ec_paramgen_curve:prime256v1"
      & " -nodes -keyout " & Tmp_Dir.all & "/server.key -out "
      & Tmp_Dir.all & "/server.csr -subj '/CN=localhost' 2>/dev/null"
      & " && echo 'subjectAltName=DNS:localhost,IP:127.0.0.1' > "
      & Tmp_Dir.all & "/ext.cnf"
      & " && openssl x509 -req -in " & Tmp_Dir.all & "/server.csr"
      & " -CA " & Tmp_Dir.all & "/ca.crt -CAkey " & Tmp_Dir.all & "/ca.key"
      & " -CAcreateserial -out " & Tmp_Dir.all
      & "/server.crt -days 365 -extfile " & Tmp_Dir.all
      & "/ext.cnf 2>/dev/null"
      & " && openssl req -newkey ec"
      & " -pkeyopt ec_paramgen_curve:prime256v1"
      & " -nodes -keyout " & Tmp_Dir.all & "/client.key -out "
      & Tmp_Dir.all & "/client.csr -subj '/CN=keel-se-client' 2>/dev/null"
      & " && openssl x509 -req -in " & Tmp_Dir.all & "/client.csr"
      & " -CA " & Tmp_Dir.all & "/ca.crt -CAkey " & Tmp_Dir.all & "/ca.key"
      & " -CAcreateserial -out " & Tmp_Dir.all
      & "/client.crt -days 365 2>/dev/null",
      Cmd_Ok);
   Check ("generate client-auth ECDSA PKI", Cmd_Ok);
   if not Cmd_Ok then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;

   Read_File_Bytes (Tmp_Dir.all & "/ca.crt", CA_Buf, CA_Len, Cmd_Ok);
   Check ("read CA cert", Cmd_Ok);
   Read_File_Bytes (Tmp_Dir.all & "/client.crt", Cert_Buf, Cert_Len, Cmd_Ok);
   Check ("read client cert", Cmd_Ok);

   declare
      F : File_Type;
   begin
      Create (F, Out_File, Conf.all);
      Put_Line (F, "listener " & Port_S & " 127.0.0.1");
      Put_Line (F, "allow_anonymous true");
      Put_Line (F, "require_certificate true");
      Put_Line (F, "cafile " & Tmp_Dir.all & "/ca.crt");
      Put_Line (F, "certfile " & Tmp_Dir.all & "/server.crt");
      Put_Line (F, "keyfile " & Tmp_Dir.all & "/server.key");
      Close (F);
   end;

   declare
      Args : Argument_List :=
        [1 => new String'("-c"), 2 => new String'(Conf.all)];
   begin
      Pid := Non_Blocking_Spawn (Broker.all, Args);
      Free (Args (1));
      Free (Args (2));
   end;

   for Attempt in 1 .. 60 loop
      Connect (Tcp, Port, Done);
      exit when Done;
      delay 0.05;
   end loop;
   Check ("mosquitto client-auth TLS listener", Done);

   TLS.Use_Secure_Element (Model_Sign'Unrestricted_Access, St);
   Check ("attach secure-element model", St = Ok);

   Connect (Key_Tcp, Port, Done);
   TLS.Open
     (Key_Ses, "localhost", CA_Buf (1 .. CA_Len), Cfg, St,
      Client_Cert => Cert_Buf (1 .. Cert_Len),
      Client_Key  => Cert_Buf (1 .. Cert_Len));
   Check ("Open rejects Secure_Element with a software key",
          St = Invalid_Config);
   Close (Key_Tcp);

   if Done then
      TLS.Open
        (Session, "localhost", CA_Buf (1 .. CA_Len), Cfg, St,
         Client_Cert => Cert_Buf (1 .. Cert_Len));
      Check ("TLS.Open with Secure_Element and empty Client_Key", St = Ok);
      Do_Handshake (Session, 8.0, St);
      Check ("client-auth handshake signed by the secure-element model",
             St = Ok
             and then TLS.State_Of (Session) = TLS.Connected
             and then Sign_Count > 0);
      TLS.Close (Session, Cls);
      Close (Tcp);

      Refuse_Sign := True;
      Sign_Count := 0;
      Connect (Refuse_Tcp, Port, Done);
      Check ("reconnect for refuse-to-sign handshake", Done);
      TLS.Open
        (Refuse_Ses, "localhost", CA_Buf (1 .. CA_Len), Cfg, St,
         Client_Cert => Cert_Buf (1 .. Cert_Len));
      Check ("TLS.Open for refuse-to-sign", St = Ok);
      Do_Handshake (Refuse_Ses, 8.0, St);
      Check ("handshake fails when the element refuses to sign",
             St /= Ok
             and then TLS.State_Of (Refuse_Ses) /= TLS.Connected
             and then Sign_Count > 0);
      TLS.Close (Refuse_Ses, Cls);
      Close (Refuse_Tcp);
   end if;

   if Pid /= Invalid_Pid then
      Kill (Pid, Hard_Kill => False);
      delay 0.1;
      Kill (Pid, Hard_Kill => True);
   end if;
   Run_Cmd ("rm -rf " & Tmp_Dir.all, Cmd_Ok);

   Put_Line ("tls_se_host:" & Natural'Image (Passed) & " passed,"
             & Natural'Image (Failed) & " failed");
   Put_Line
     ("note: ATECC608B hardware was not present; signing used the host model");
   if Failed /= 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Tls_Se_Host;
