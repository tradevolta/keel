--  SPDX-License-Identifier: Apache-2.0
with Ada.Command_Line;
with Ada.Text_IO;
with Keel.Device;
with Keel.Device.Modem;
with Keel.Time;
with Keel.Telephony;
with Keel.Telephony.AT_Syntax;
with Keel.Telephony.Line_Reader;
with Keel.Telephony.Fake_Transport;
with Keel.Telephony.Test_Modem;
use Ada.Text_IO;
use Keel.Time;
use Keel.Telephony;
use Keel.Telephony.Fake_Transport;
use type Keel.Telephony.AT_Syntax.URC_Kind;

procedure Telephony_Host is
   Test_Info_Size : constant := 1_024;
   Test_Line_Size : constant := 256;
   Test_Command_Size : constant := 128;
   package Modem renames Keel.Telephony.Test_Modem.Core;
   use Modem;
   Final_Success : constant Modem.Outcome := Modem.Outcome'(Succeeded);
   Final_Rejected : constant Modem.Outcome := Modem.Outcome'(Rejected);
   Final_Numbered : constant Modem.Outcome := Modem.Outcome'(Numbered);
   Final_Expired : constant Modem.Outcome := Modem.Outcome'(Expired);
   Final_Too_Long : constant Modem.Outcome := Modem.Outcome'(Too_Long);
   Final_Transport_Error : constant Modem.Outcome := Modem.Outcome'(Transport_Error);
   Purpose_Identity : constant Modem.Command_Purpose := Modem.Command_Purpose'(Identity);
   Purpose_SIM : constant Modem.Command_Purpose := Modem.Command_Purpose'(SIM_Status);
   Purpose_Registration : constant Modem.Command_Purpose := Modem.Command_Purpose'(Packet_Registration);
   use type Keel.Time.Time_Span;
   Failures : Natural := 0;
   M : Modem.Handle;
   Stat : Modem.Status;
   Now : Keel.Time.Time := Keel.Time.Time (1_000_000);
   Info : String (1 .. Test_Info_Size);
   Info_Last : Natural := 0;
   Last_Result : Modem.Command_Result;
   Command_Buffer : String (1 .. 256);
   Sent : Natural := 0;
   Line : String (1 .. Test_Line_Size);
   Offset_Command : constant String (300 .. 306) := "AT+CGMI";

   CR : constant Character := Character'Val (13);
   LF : constant Character := Character'Val (10);
   Bad_Command : constant String := "AT+CGMI" & CR & "AT+BAD";

   procedure Check (Name : String; OK : Boolean) is
   begin
      Put_Line ((if OK then "ok: " else "FAIL: ") & Name);
      if not OK then
         Failures := Failures + 1;
      end if;
   end Check;

   procedure Tick is
   begin
      Step (M, Now, Stat);
      Now := Keel.Time."+" (Now, Keel.Time.Milliseconds (10));
   end Tick;

   procedure Take is
   begin
      Take_Result (M, Info, Info_Last, Last_Result, Stat);
   end Take;

   procedure Send_Reply (Text : String) is
   begin
      Fake_Transport.Peer_Send (Text & CR & LF);
   end Send_Reply;

   procedure Expect_Sent (Expected : String) is
   begin
      for Try in 1 .. Integer (Test_Command_Size) + 10 loop
         exit when Fake_Transport.Device_Pending_Of = Expected'Length + 1;
         Tick;
      end loop;
      Fake_Transport.Peer_Take (Command_Buffer, Sent);
      Check ("sent """ & Expected & """",
             Sent = Expected'Length + 1
             and then Command_Buffer (1 .. Sent) = Expected & CR);
   end Expect_Sent;

   procedure Run_Command
     (Expected : String; Reply : String; Want_Status : Modem.Status)
   is
   begin
      Expect_Sent (Expected);
      Send_Reply (Reply);
      Tick;
      Take;
      Check ("result for " & Expected,
             Stat = Ok and then Last_Result.Result_Status = Want_Status);
   end Run_Command;

   function Is_Text (Expected : String) return Boolean is
     (Info_Last = Expected'Length
      and then Info (1 .. Info_Last) = Expected);

   procedure Take_URC (Expected : String; Want_Overflow : Boolean := False) is
      Last : Natural := 0;
      Overflow : Boolean := False;
   begin
      Next_URC (M, Line, Last, Overflow, Stat);
      Check ("URC """ & Expected & """",
             Stat = Ok and then Last = Expected'Length
             and then Line (1 .. Last) = Expected
             and then Overflow = Want_Overflow);
   end Take_URC;

   procedure Begin_Test is
   begin
      Close (M, Stat);
      Fake_Transport.Reset;
      Now := Keel.Time.Time (1_000_000);
   end Begin_Test;

   procedure Expect_Initial (I : Positive) is
   begin
      case I is
         when 1 => Expect_Sent ("AT");
         when 2 => Expect_Sent ("ATE0");
         when 3 => Expect_Sent ("AT+CPIN?");
         when 4 => Expect_Sent ("AT+CREG?");
         when 5 => Expect_Sent ("AT+CGREG?");
         when 6 => Expect_Sent ("AT+CSQ");
         when others => null;
      end case;
   end Expect_Initial;

   procedure Initial_Reply
     (I : Positive; Registered : Boolean := True; Echo : Boolean := False)
   is
   begin
      if Echo then
         case I is
            when 1 => Send_Reply ("AT");
            when 2 => Send_Reply ("ATE0");
            when 3 => Send_Reply ("AT+CPIN?");
            when 4 => Send_Reply ("AT+CREG?");
            when 5 => Send_Reply ("AT+CGREG?");
            when 6 => Send_Reply ("AT+CSQ");
            when others => null;
         end case;
      end if;
      case I is
         when 1 | 2 => Send_Reply ("OK");
         when 3 => Send_Reply ("+CPIN: READY" & CR & LF & "OK");
         when 4 => Send_Reply ("+CREG: 0,1" & CR & LF & "OK");
         when 5 =>
            Send_Reply ((if Registered
                         then "+CGREG: 0,1" & CR & LF & "OK"
                         else "+CGREG: 0,2" & CR & LF & "OK"));
         when 6 => Send_Reply ("+CSQ: 20,99" & CR & LF & "OK");
         when others => null;
      end case;
   end Initial_Reply;

   procedure Initial_Setup
     (Registered : Boolean := True; Echo : Boolean := False)
   is
   begin
      Fake_Transport.Open;
      Open (M, Stat);
      Check ("Open", Stat = Ok and then State_Of (M) = Probing
             and then Pending_Of (M) = 6);
      for I in 1 .. 6 loop
         Expect_Initial (I);
         Initial_Reply (I, Registered, Echo);
         Tick;
         Take;
         Check ("probe " & I'Image & " succeeds",
                Stat = Ok and then Last_Result.Final = Final_Success);
      end loop;
   end Initial_Setup;

   procedure Parser_Tests is
      N : Natural;
      Found : Boolean;
      SIM : Keel.Telephony.SIM_State;
      Network : Keel.Telephony.Network_State;
      Signal : Keel.Telephony.Signal_Quality;
   begin
      Parse_Number ("0", 99, N, Found);
      Check ("number zero", Found and then N = 0);
      Parse_Number ("00031", 99, N, Found);
      Check ("leading zeroes", Found and then N = 31);
      Parse_Number ("", 99, N, Found);
      Check ("empty number rejected", not Found);
      Parse_Number ("12x", 99, N, Found);
      Check ("trailing character rejected", not Found);
      Parse_Number ("-1", 99, N, Found);
      Check ("negative rejected", not Found);
      Parse_Number ("100", 99, N, Found);
      Check ("out of range rejected", not Found);
      Parse_Number ("9999999999", 99_999_999, N, Found);
      Check ("long number rejected without overflow", not Found);

      Parse_SIM_Line ("+CPIN: READY", SIM, Found);
      Check ("SIM READY", Found and then SIM = Ready);
      Parse_SIM_Line ("+CPIN: SIM PIN", SIM, Found);
      Check ("SIM PIN locked", Found and then SIM = Locked);
      Parse_SIM_Line ("+CPIN: SIM PUK", SIM, Found);
      Check ("SIM PUK locked", Found and then SIM = Locked);
      Parse_SIM_Line ("+CPIN: PH-NET PIN", SIM, Found);
      Check ("network lock locked", Found and then SIM = Locked);
      Parse_SIM_Line ("+CPIN: NOT INSERTED", SIM, Found);
      Check ("SIM missing", Found and then SIM = Missing);
      Parse_SIM_Line ("+CPIN: NOT READY", SIM, Found);
      Check ("SIM initializing", Found and then SIM = Unknown);
      Parse_SIM_Line ("+CPIN: READYFOO", SIM, Found);
      Check ("SIM suffix rejected", Found and then SIM = Unknown);
      Parse_SIM_Line ("+CPIN: READY   ", SIM, Found);
      Check ("SIM trailing spaces accepted", Found and then SIM = Ready);
      Parse_SIM_Line ("+CPIN:    ", SIM, Found);
      Check ("SIM spaces are not a status", not Found and then SIM = Unknown);
      Parse_SIM_Line ("+CPINS: READY", SIM, Found);
      Check ("SIM prefix rejected", not Found);

      Parse_Registration_Line ("+CGREG: 1", "+CGREG", Network, Found);
      Check ("single-field home registration", Found and then Network = Home);
      Parse_Registration_Line ("+CREG: 4", "+CREG", Network, Found);
      Check ("one-field registration 4 accepted", Found and then Network = Unknown);
      Parse_Registration_Line ("+CGREG: 5", "+CGREG", Network, Found);
      Check ("one-field roaming registration", Found and then Network = Roaming);
      Parse_Registration_Line
        ("+CREG: 1,""1234"",""5678""", "+CREG", Network, Found);
      Check ("quoted location fields ignored", Found and then Network = Home);
      Parse_Registration_Line ("+CREG: 1,,,7", "+CREG", Network, Found);
      Check ("empty location fields ignored", Found and then Network = Home);
      Parse_Registration_Line ("+CREG: 0,1", "+CREG", Network, Found);
      Check ("home registration", Found and then Network = Home);
      Parse_Registration_Line ("+CGREG: 0,5", "+CGREG", Network, Found);
      Check ("roaming registration", Found and then Network = Roaming);
      Parse_Registration_Line ("+CGREG: 2", "+CGREG", Network, Found);
      Check ("unsolicited searching", Found and then Network = Searching);
      Parse_Registration_Line ("+CGREG: 0,3", "+CGREG", Network, Found);
      Check ("registration denied", Found and then Network = Denied);
      Parse_Registration_Line
        ("+CGREG: 0,1,""1234"",""ABCD"",7", "+CGREG", Network, Found);
      Check ("extra registration fields ignored", Found and then Network = Home);
      Parse_Registration_Line ("+CGREG: 0,", "+CGREG", Network, Found);
      Check ("empty registration field rejected", not Found);
      Parse_Registration_Line ("+CGREG: 0,9", "+CGREG", Network, Found);
      Check ("unknown registration rejected", not Found);
      Parse_Registration_Line ("+CEREG: 1", "+CREG", Network, Found);
      Check ("wrong registration tag rejected", not Found);

      Parse_Signal_Line ("+CSQ: 0,99", Signal, Found);
      Check ("CSQ zero", Found and then Signal.Valid and then RSSI_Dbm (Signal) = -113);
      Parse_Signal_Line ("+CSQ: 31,99", Signal, Found);
      Check ("CSQ maximum", Found and then Signal.Valid and then RSSI_Dbm (Signal) = -51);
      Parse_Signal_Line ("+CSQ: 99,99", Signal, Found);
      Check ("CSQ unknown", Found and then not Signal.Valid);
      Parse_Signal_Line ("+CSQ: 32,99", Signal, Found);
      Check ("CSQ illegal level rejected", not Found);
      Parse_Signal_Line ("+CSQ: x,99", Signal, Found);
      Check ("CSQ nonnumeric rejected", not Found);
   end Parser_Tests;

   procedure AT_Tests is
      Tag : String (1 .. Keel.Telephony.AT_Syntax.Max_Tag_Length);
      Last : Natural;
      Found : Boolean;
   begin
      Check ("valid AT", Keel.Telephony.AT_Syntax.Valid_Command ("AT"));
      Check ("valid query", Keel.Telephony.AT_Syntax.Valid_Command ("AT+CGREG?"));
      Check ("control character rejected",
             not Keel.Telephony.AT_Syntax.Valid_Command (Bad_Command));
      Check ("lowercase AT rejected",
             not Keel.Telephony.AT_Syntax.Valid_Command ("at+CGMI"));
      Check ("empty command rejected",
             not Keel.Telephony.AT_Syntax.Valid_Command (""));
      Keel.Telephony.AT_Syntax.Tag_Of ("AT+CPIN?", Tag, Last, Found);
      Check ("tag CPIN", Found and then Tag (1 .. Last) = "+CPIN");
      Keel.Telephony.AT_Syntax.Tag_Of ("ATE0", Tag, Last, Found);
      Check ("tag E0 absent", Found and then Last = 0);
      Keel.Telephony.AT_Syntax.Tag_Of ("AT$QCRMCALL=1,1", Tag, Last, Found);
      Check ("vendor tag", Found and then Tag (1 .. Last) = "$QCRMCALL");
      Keel.Telephony.AT_Syntax.Tag_Of
        ("AT+THIS_IS_A_LONG_VENDOR_TAG=1", Tag, Last, Found);
      Check ("long tag rejected without truncation", not Found and then Last = 0);
      Check ("URC SIM", Keel.Telephony.AT_Syntax.URC_Kind_Of ("+CPIN: READY")
             = Keel.Telephony.AT_Syntax.SIM_Status);
      Check ("URC packet", Keel.Telephony.AT_Syntax.URC_Kind_Of ("+CEREG: 1")
             = Keel.Telephony.AT_Syntax.Packet_Registration);
      Check ("URC SMS", Keel.Telephony.AT_Syntax.URC_Kind_Of ("+CMTI: ""SM"",4")
             = Keel.Telephony.AT_Syntax.SMS_Index);
      Check ("URC ring", Keel.Telephony.AT_Syntax.URC_Kind_Of ("RING")
             = Keel.Telephony.AT_Syntax.Call);
      Check ("URC ready", Keel.Telephony.AT_Syntax.URC_Kind_Of ("RDY")
             = Keel.Telephony.AT_Syntax.Ready);
      Check ("URC shutdown", Keel.Telephony.AT_Syntax.URC_Kind_Of ("NORMAL POWER DOWN")
             = Keel.Telephony.AT_Syntax.Shutdown);
      Check ("OK is not URC", not Keel.Telephony.AT_Syntax.Is_Unsolicited ("OK"));
      Check ("identity is not known URC",
             not Keel.Telephony.AT_Syntax.Is_Unsolicited ("SIMCOM_LTE"));
      Check ("call URC prefix",
             Keel.Telephony.AT_Syntax.URC_Kind_Of ("NO CARRIER: busy")
             = Keel.Telephony.AT_Syntax.Call);
   end AT_Tests;

   procedure Reader_Tests is
      package Small is new Keel.Telephony.Line_Reader (8);
      R : Small.Reader;
      B : String (1 .. 8);
      Last : Natural;
      Complete, Overflow : Boolean;
      Two : constant String := "AT";
      Digits_Text : constant String := "123456789";
      OK_Text : constant String := "OK";
      CRLF_OK : constant String := "OK" & CR & LF;
   begin
      Small.Reset (R);
      for C of Two loop
         Small.Push (R, C, B, Last, Complete, Overflow);
      end loop;
      Small.Push (R, CR, B, Last, Complete, Overflow);
      Check ("reader CR ends line", Complete and then Last = 2
             and then B (1 .. Last) = "AT" and then not Overflow);
      Small.Push (R, LF, B, Last, Complete, Overflow);
      Check ("reader consumes CRLF LF", not Complete and then Last = 0);
      Small.Push (R, 'A', B, Last, Complete, Overflow);
      Check ("reader waits for end", not Complete and then Last = 0);
      Small.Push (R, LF, B, Last, Complete, Overflow);
      Check ("reader accepts bare LF", Complete and then Last = 1 and then B (1) = 'A');
      declare
         LF_Count : Natural := 0;
         Saw_OK : Boolean := False;
      begin
         for C of CRLF_OK loop
            Small.Push (R, C, B, Last, Complete, Overflow);
            if Complete then
               LF_Count := LF_Count + 1;
               Saw_OK := Last = 2 and then B (1 .. Last) = "OK";
            end if;
         end loop;
         Check ("CRLF produces one completed line", LF_Count = 1 and Saw_OK);
      end;
      for C of Digits_Text loop
         Small.Push (R, C, B, Last, Complete, Overflow);
         Check ("reader buffers or discards one byte", Last = 0 and then not Complete);
      end loop;
      Small.Push (R, CR, B, Last, Complete, Overflow);
      Check ("reader overflow discarded through CR", Complete and then Last = 0
             and then Overflow);
      for C of OK_Text loop
         Small.Push (R, C, B, Last, Complete, Overflow);
      end loop;
      Small.Push (R, CR, B, Last, Complete, Overflow);
      Check ("reader recovers after overflow", Complete and then Last = 2
             and then B (1 .. Last) = "OK" and then not Overflow);
   end Reader_Tests;

   procedure Open_Tests is
   begin
      Begin_Test;
      Open (M, Stat);
      Check ("Open before transport reports Not_Open", Stat = Keel.Telephony.Not_Open
             and then State_Of (M) = Keel.Telephony.Closed);
      Fake_Transport.Open;
      Open (M, Stat);
      Check ("Open queues probes", Stat = Keel.Telephony.Ok and then Pending_Of (M) = 6);
      Open (M, Stat);
      Check ("second Open is In_Use", Stat = Keel.Telephony.In_Use);
      Submit (M, Offset_Command, Stat);
      Check ("queue accepts seventh command", Stat = Keel.Telephony.Ok and then Pending_Of (M) = 7);
      Submit (M, "AT+CGMM", Stat);
      Check ("queue accepts eighth command", Stat = Keel.Telephony.Ok and then Pending_Of (M) = 8);
      Submit (M, "AT+CGSN", Stat);
      Check ("queue full", Stat = Keel.Telephony.No_Resources and then Pending_Of (M) = 8);
      Submit (M, Bad_Command, Stat);
      Check ("injection rejected", Stat = Keel.Telephony.Invalid_Config and then Pending_Of (M) = 8);
      Close (M, Stat);
      Check ("Close resets and leaves transport open",
             Stat = Keel.Telephony.Ok and then State_Of (M) = Keel.Telephony.Closed
             and then Fake_Transport.Is_Open);
   end Open_Tests;

   procedure Pipeline_Test (Echo : Boolean := False) is
      R : Modem.Reading;
   begin
      Begin_Test;
      Initial_Setup (True, Echo);
      R := Reading_Of (M);
      Check ("SIM ready after probes", R.SIM = Keel.Telephony.Ready);
      Check ("PS and CS home", R.Packet = Keel.Telephony.Home and then R.Circuit = Keel.Telephony.Home);
      Check ("registered only after SIM and PS", State_Of (M) = Keel.Telephony.Registered);
      Check ("signal and RSSI", R.Signal.Valid and then RSSI_Dbm (R.Signal) = -73);
      Check ("all probes taken", Pending_Of (M) = 0 and then not Active_Of (M)
             and then URC_Ready_Of (M) = 0);
   end Pipeline_Test;

   procedure Registration_Tests is
   begin
      Begin_Test;
      Initial_Setup (False);
      Check ("no PS registration is recoverable", State_Of (M) = Keel.Telephony.SIM_Ready
             and then Reading_Of (M).SIM = Keel.Telephony.Ready
             and then Reading_Of (M).Packet = Keel.Telephony.Searching);
      Send_Reply ("+CGREG: 1");
      Tick;
      Check ("async PS registration", State_Of (M) = Keel.Telephony.Registered);
      Take_URC ("+CGREG: 1");
      Send_Reply ("+CPIN: NOT INSERTED");
      Tick;
      Check ("SIM removal leaves probing", State_Of (M) = Keel.Telephony.Probing
             and then Reading_Of (M).SIM = Keel.Telephony.Missing);
      Take_URC ("+CPIN: NOT INSERTED");
      Send_Reply ("+CPIN: READY");
      Tick;
      Check ("SIM restored", State_Of (M) = Keel.Telephony.Registered);
      Take_URC ("+CPIN: READY");
   end Registration_Tests;

   procedure Command_Tests is
   begin
      Begin_Test;
      Initial_Setup;
      Submit (M, "AT+CGMI", Stat, Purpose => Purpose_Identity);
      Run_Command ("AT+CGMI", "SIMCOM_LTE" & CR & LF & "OK", Keel.Telephony.Ok);
      Check ("identity info kept", Is_Text ("SIMCOM_LTE")
             and then Last_Result.Purpose = Purpose_Identity
             and then Last_Result.Final = Final_Success);
      Submit (M, "AT+BAD", Stat);
      Run_Command ("AT+BAD", "ERROR", Keel.Telephony.Modem_Error);
      Check ("ordinary ERROR", Last_Result.Final = Final_Rejected);
      Submit (M, "AT+BAD", Stat);
      Run_Command ("AT+BAD", "+CME ERROR: 10", Keel.Telephony.Modem_Error);
      Check ("numbered error", Last_Result.Final = Final_Numbered
             and then Last_Result.Error_Code = 10);
      Check ("user error does not fail modem", State_Of (M) = Keel.Telephony.Registered);
      Submit (M, "AT+BAD", Stat);
      Expect_Sent ("AT+BAD");
      Send_Reply ("+CMTI: ""SM"",4" & CR & LF & "ERROR");
      Tick;
      Take;
      Check ("SMS URC does not become command info", Last_Result.Final = Final_Rejected);
      Take_URC ("+CMTI: ""SM"",4");
      Check ("SMS URC queue drained", URC_Ready_Of (M) = 0);
      Submit (M, "AT+CGMI", Stat, Purpose => Purpose_Identity);
      Expect_Sent ("AT+CGMI");
      Send_Reply ("+CGREG: 1");
      Tick;
      Check ("async URC updates registration while command active",
             State_Of (M) = Keel.Telephony.Registered and then Reading_Of (M).Packet = Keel.Telephony.Home);
      Send_Reply ("SIMCOM_LTE" & CR & LF & "OK");
      Tick;
      Take;
      Check ("command completes with URC still queued", Last_Result.Final = Final_Success
             and then URC_Ready_Of (M) = 1);
      Take_URC ("+CGREG: 1");
   end Command_Tests;

   procedure Recovery_Tests is
      package Wide is new Keel.Device.Modem
        (Max_Info => 1_024,
         Write => Keel.Telephony.Fake_Transport.Write,
         Read => Keel.Telephony.Fake_Transport.Read,
         Is_Open => Keel.Telephony.Fake_Transport.Is_Open);
      Wide_M : Wide.Handle;
      Wide_Result : Wide.Command_Result;
      use type Wide.Outcome;
   begin
      Begin_Test;
      Initial_Setup;
      Submit (M, "AT+CEREG?", Stat, Purpose => Purpose_Registration);
      Run_Command ("AT+CEREG?", "+CEREG: 1" & CR & LF & "OK", Keel.Telephony.Ok);
      Check ("CEREG registration reply accepted",
             Last_Result.Final = Final_Success
             and then Reading_Of (M).Packet = Keel.Telephony.Home);
      Submit (M, "AT+CPIN?", Stat, Purpose => Purpose_SIM);
      Run_Command ("AT+CPIN?", "UNEXPECTED" & CR & LF & "OK", Keel.Telephony.Malformed_Response);
      Check ("malformed SIM reply is recoverable",
             Last_Result.Final = Final_Rejected
             and then State_Of (M) = Keel.Telephony.Registered
             and then Is_Text ("UNEXPECTED"));
      Submit (M, "AT+CGREG?", Stat, Purpose => Purpose_Registration);
      Run_Command ("AT+CGREG?", "+CGREG: 0,9" & CR & LF & "OK", Keel.Telephony.Malformed_Response);
      Check ("unknown registration does not fail the modem",
             Last_Result.Final = Final_Rejected
             and then State_Of (M) = Keel.Telephony.Registered
             and then Reading_Of (M).Packet = Keel.Telephony.Home);
      Submit (M, "AT+CGMI", Stat);
      Run_Command ("AT+CGMI", "SIMCOM_LTE" & CR & LF & "OK", Keel.Telephony.Ok);
      Check ("ordinary command after malformed replies", Is_Text ("SIMCOM_LTE"));

      Begin_Test;
      Fake_Transport.Open;
      Wide.Open (Wide_M, Stat);
      for Probe in 1 .. 6 loop
         for Try in 1 .. 20 loop
            Wide.Step (Wide_M, Now, Stat);
            Now := Keel.Time."+" (Now, Keel.Time.Milliseconds (10));
            exit when Fake_Transport.Device_Pending_Of > 0;
         end loop;
         Fake_Transport.Peer_Take (Command_Buffer, Sent);
         case Probe is
            when 1 | 2 => Send_Reply ("OK");
            when 3 => Send_Reply ("+CPIN: READY" & CR & LF & "OK");
            when 4 => Send_Reply ("+CREG: 1" & CR & LF & "OK");
            when 5 => Send_Reply ("+CGREG: 1" & CR & LF & "OK");
            when 6 => Send_Reply ("+CSQ: 20,99" & CR & LF & "OK");
            when others => null;
         end case;
         for Try in 1 .. 20 loop
            Wide.Step (Wide_M, Now, Stat);
            Now := Keel.Time."+" (Now, Keel.Time.Milliseconds (10));
            exit when Wide.Result_Ready_Of (Wide_M);
         end loop;
         Wide.Take_Result (Wide_M, Info, Info_Last, Wide_Result, Stat);
         Check ("wide initial probe " & Probe'Image & " succeeds",
                Stat = Keel.Telephony.Ok
                and then Wide_Result.Final = Wide.Succeeded);
      end loop;
      Wide.Submit (Wide_M, "AT+CPIN?", Stat,
                   Purpose => Wide.SIM_Status);
      for Try in 1 .. 20 loop
         Wide.Step (Wide_M, Now, Stat);
         Now := Keel.Time."+" (Now, Keel.Time.Milliseconds (10));
         exit when Fake_Transport.Device_Pending_Of > 0;
      end loop;
      Fake_Transport.Peer_Take (Command_Buffer, Sent);
      Check ("wide engine sent CPIN query",
             Sent = 9 and then Command_Buffer (1 .. Sent) = "AT+CPIN?" & CR);
      Fake_Transport.Peer_Send ([1 .. 250 => 'A'] & CR & LF
                                & "+CPIN: READY" & CR & LF & "OK" & CR & LF);
      for Try in 1 .. 20 loop
         Wide.Step (Wide_M, Now, Stat);
         Now := Keel.Time."+" (Now, Keel.Time.Milliseconds (10));
         exit when Wide.Result_Ready_Of (Wide_M);
      end loop;
      Wide.Take_Result (Wide_M, Info, Info_Last, Wide_Result, Stat);
      Check ("oversized collected text never reaches parser",
             Stat = Keel.Telephony.Ok
             and then Wide_Result.Result_Status = Keel.Telephony.Overflow
             and then Wide_Result.Final = Wide.Too_Long
             and then Wide_Result.Info_Length > 256);
   end Recovery_Tests;

   procedure Failure_Tests is
   begin
      Begin_Test;
      Initial_Setup;
      Submit (M, "AT+CGMI", Stat, Timeout_Ms => 100);
      Expect_Sent ("AT+CGMI");
      Now := Keel.Time."+" (Now, Keel.Time.Milliseconds (200));
      Tick;
      Check ("timeout fails modem", Stat = Keel.Telephony.Failed and then State_Of (M) = Keel.Telephony.Failed);
      Take;
      Check ("timeout result", Last_Result.Final = Final_Expired
             and then Last_Result.Result_Status = Keel.Telephony.Timeout and then Is_Text (""));
      Send_Reply ("SIMCOM_LATE" & CR & LF & "OK");
      Tick;
      Check ("late reply cannot overwrite timeout", not Result_Ready_Of (M)
             and then Is_Text (""));

      Begin_Test;
      Initial_Setup;
      Send_Reply ("NORMAL POWER DOWN");
      Tick;
      Check ("shutdown URC stops engine", Stat = Keel.Telephony.Failed
             and then State_Of (M) = Keel.Telephony.Failed);
      Take_URC ("NORMAL POWER DOWN");
      Submit (M, "AT+CGMI", Stat);
      Check ("submit after failure reports Not_Ready", Stat = Keel.Telephony.Not_Ready);
      Close (M, Stat);
      Open (M, Stat);
      Check ("Close and Open recover a failed handle", Stat = Keel.Telephony.Ok
             and then State_Of (M) = Keel.Telephony.Probing);

      Begin_Test;
      Initial_Setup;
      Submit (M, "AT+CGMI", Stat);
      Expect_Sent ("AT+CGMI");
      Set_Read_Status (Keel.Telephony.Io_Error);
      Tick;
      Take;
      Check ("transport I/O failure is reported", Last_Result.Final = Final_Transport_Error
             and then Last_Result.Result_Status = Keel.Telephony.Io_Error
             and then State_Of (M) = Keel.Telephony.Failed);

      Begin_Test;
      Initial_Setup;
      Submit (M, "AT+CGMI", Stat, Purpose => Purpose_Identity);
      Expect_Sent ("AT+CGMI");
      Fake_Transport.Peer_Send ([1 .. 300 => 'A'] & CR & LF & "OK" & CR & LF);
      for Try in 1 .. 10 loop
         exit when Result_Ready_Of (M);
         Tick;
      end loop;
      Take;
      Check ("long reply reports overflow", Last_Result.Result_Status = Keel.Telephony.Overflow
             and then Last_Result.Final = Final_Too_Long
             and then Last_Result.Overflow);
      Check ("overflow does not lose modem state", State_Of (M) = Keel.Telephony.Registered);

      Begin_Test;
      Initial_Setup;
      Submit (M, "AT+CGMI", Stat);
      Expect_Sent ("AT+CGMI");
      Fake_Transport.Peer_Send ([1 .. 300 => 'A'] & CR & LF);
      for Try in 1 .. 10 loop
         exit when Result_Ready_Of (M);
         Tick;
      end loop;
      Take;
      Check ("oversized command completed", Last_Result.Final = Final_Too_Long);
      Submit (M, "AT+CGMI", Stat);
      Expect_Sent ("AT+CGMI");
      Send_Reply ("+CPIN: NOT INSERTED");
      Send_Reply ("OK");
      Tick;
      Check ("late final code does not finish next command", not Result_Ready_Of (M)
             and then Active_Of (M));
      Check ("URC retained while discarding late result",
             Reading_Of (M).SIM = Keel.Telephony.Missing and then URC_Ready_Of (M) = 1);
      Take_URC ("+CPIN: NOT INSERTED");
      Send_Reply ("SIMCOM_LTE" & CR & LF & "OK");
      Tick;
      Take;
      Check ("command works after draining oversized result",
             Last_Result.Final = Final_Success and then Is_Text ("SIMCOM_LTE"));

      Begin_Test;
      Initial_Setup;
      Submit (M, "AT+CGMI", Stat);
      Expect_Sent ("AT+CGMI");
      for I in 1 .. 3 loop
         Fake_Transport.Peer_Send ([1 .. 200 => 'A'] & CR & LF);
      end loop;
      Send_Reply ("ERROR");
      for Try in 1 .. 10 loop
         exit when Result_Ready_Of (M);
         Tick;
      end loop;
      Take;
      Check ("overflow preserves modem failure",
             Last_Result.Result_Status = Keel.Telephony.Modem_Error
             and then Last_Result.Final = Final_Rejected
             and then Last_Result.Overflow);

      Begin_Test;
      Initial_Setup;
      Fake_Transport.Peer_Send ([1 .. 300 => 'A'] & CR & LF);
      for Try in 1 .. 10 loop
         exit when URC_Ready_Of (M) > 0;
         Tick;
      end loop;
      Check ("idle oversized line queued", URC_Ready_Of (M) = 1
             and then Counts_Of (M).Dropped >= 1);
      Take_URC ("", Want_Overflow => True);

      Begin_Test;
      Initial_Setup;
      for I in 1 .. 9 loop
         Send_Reply ("+CREG: 1");
      end loop;
      Tick;
      Check ("URC queue bounded, newest dropped", URC_Ready_Of (M) = 8
             and then Counts_Of (M).URC_Dropped = 1);
      for I in 1 .. 8 loop
         Take_URC ("+CREG: 1");
      end loop;
      Check ("all retained URCs drained", URC_Ready_Of (M) = 0);
      declare
         URC_Last : Natural;
         URC_Overflow : Boolean;
      begin
         Next_URC (M, Line, URC_Last, URC_Overflow, Stat);
         Check ("empty URC queue reports Would_Block", Stat = Keel.Telephony.Would_Block
                and then URC_Last = 0 and then not URC_Overflow);
      end;
   end Failure_Tests;

   procedure Partial_Transport_Test is
   begin
      Begin_Test;
      Set_Read_Chunk (1);
      Set_Write_Chunk (1);
      Fake_Transport.Open;
      Open (M, Stat);
      Check ("partial transport Open", Stat = Keel.Telephony.Ok);
      Check ("first Step has not sent a probe", Fake_Transport.Device_Pending_Of = 0);
      Tick;
      Check ("first Step stages the probe", Fake_Transport.Device_Pending_Of = 0
             and then Active_Of (M));
      for Try in 1 .. 3 loop
         Tick;
      end loop;
      Check ("subsequent Steps send the staged probe", Fake_Transport.Device_Pending_Of = 3);
      for I in 1 .. 6 loop
         Expect_Initial (I);
         Initial_Reply (I);
         for Try in 1 .. 40 loop
            exit when Result_Ready_Of (M);
            Tick;
         end loop;
         Take;
         Check ("chunked probe " & I'Image, Last_Result.Final = Final_Success);
      end loop;
      Check ("chunked transport reaches registered", State_Of (M) = Keel.Telephony.Registered);
   end Partial_Transport_Test;

   procedure Compatibility_Tests is
   begin
      Check ("status order matches Device.Status",
             Modem.Status'Pos (Keel.Telephony.Ok) = Keel.Device.Status'Pos (Keel.Device.Ok)
             and then Modem.Status'Pos (Keel.Telephony.In_Use)
                      = Keel.Device.Status'Pos (Keel.Device.In_Use)
             and then Modem.Status'Pos (Keel.Telephony.Not_Open)
                      = Keel.Device.Status'Pos (Keel.Device.Not_Open)
             and then Modem.Status'Pos (Keel.Telephony.Not_Supported)
                      = Keel.Device.Status'Pos (Keel.Device.Not_Supported)
             and then Modem.Status'Pos (Keel.Telephony.Invalid_Config)
                      = Keel.Device.Status'Pos (Keel.Device.Invalid_Config)
             and then Modem.Status'Pos (Keel.Telephony.Io_Error)
                      = Keel.Device.Status'Pos (Keel.Device.Io_Error)
             and then Modem.Status'Pos (Keel.Telephony.Not_Ready)
                      = Keel.Device.Status'Pos (Keel.Device.Not_Ready));
   end Compatibility_Tests;

begin
   Compatibility_Tests;
   Parser_Tests;
   AT_Tests;
   Reader_Tests;
   Open_Tests;
   Pipeline_Test;
   Pipeline_Test (True);
   Registration_Tests;
   Command_Tests;
   Recovery_Tests;
   Failure_Tests;
   Partial_Transport_Test;
   Close (M, Stat);
   if Failures > 0 then
      Put_Line (Failures'Image & " FAILED");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   else
      Put_Line ("all passed");
   end if;
end Telephony_Host;
