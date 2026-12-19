--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.MQTT against Eclipse Mosquitto on this machine (design
--  section 11): two MQTT 3.1.1 clients, then two MQTT 5.0 clients,
--  connect, subscribe at QoS 1, publish at QoS 0 and 1, keep-alive,
--  unsubscribe and disconnect. It starts its own broker on a free
--  loopback port; without a mosquitto executable it says so and
--  passes, so CI installs one.
with Ada.Text_IO;      use Ada.Text_IO;
with Ada.Command_Line;
with Ada.Real_Time;    use Ada.Real_Time;
with GNAT.OS_Lib;      use GNAT.OS_Lib;
with Keel.Time;
with Keel.Net;         use Keel.Net;
with Keel.Net.MQTT;    use Keel.Net.MQTT;
with Socket_Streams;   use Socket_Streams;

procedure Mqtt_Interop is
   Start : constant Ada.Real_Time.Time := Clock;
   Passed, Failed : Natural := 0;

   function Now return Keel.Time.Time is
     (Keel.Time.Time (To_Duration (Clock - Start) * 1_000_000));

   procedure Check (Name : String; OK : Boolean) is
   begin
      if OK then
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

   Broker : String_Access := Locate_Exec_On_Path ("mosquitto");
   Port : constant Natural := Free_Port;
   Port_Image : constant String := Natural'Image (Port);
   Config : constant String :=
     "/tmp/keel-mqtt-interop-" & Port_Image (2 .. Port_Image'Last) & ".conf";
   Pid : Process_Id;

   Sub_Stream, Pub_Stream : Socket_Stream;
   Sub : Client (V_3_1_1, 512, 512, 4);
   Pub : Client (V_3_1_1, 512, 512, 4);
   St : Net_Status;
   Done : Boolean;

   --  Step both clients until Until_True or the deadline
   generic
      with function Until_True return Boolean;
   procedure Run_For (Seconds : Duration; Result : out Boolean);

   procedure Run_For (Seconds : Duration; Result : out Boolean) is
      Deadline : constant Ada.Real_Time.Time := Clock + To_Time_Span (Seconds);
      S1, S2 : Net_Status;
   begin
      loop
         Step (Sub, Sub_Stream, Now, S1);
         Step (Pub, Pub_Stream, Now, S2);
         Result := Until_True;
         exit when Result or else Clock > Deadline;
         delay 0.01;
      end loop;
   end Run_For;

   Received : Natural := 0;
   Got_QoS0, Got_QoS1 : Boolean := False;

   function Both_Connected return Boolean is
     (State_Of (Sub) = Connected and then State_Of (Pub) = Connected);
   function Granted return Boolean is
     (Request_Of (Sub) = Granted_At_Least_Once);
   function Delivered return Boolean is
      TF, TL, PF, PL : Natural;
      Found : Boolean;
   begin
      Next (Sub, TF, TL, PF, PL, Found);
      if Found then
         if Text_Of (Sub, TF, TL) = "keel/interop/temp" then
            if Text_Of (Sub, PF, PL) = "21.5"
              and then Level_Of (Sub) = At_Most_Once
            then
               Got_QoS0 := True;
            elsif Text_Of (Sub, PF, PL) = "22.0"
              and then Level_Of (Sub) = At_Least_Once
            then
               Got_QoS1 := True;
            end if;
         end if;
         Received := Received + 1;
         Release (Sub);
      end if;
      return Got_QoS0 and then Got_QoS1 and then Pending_Of (Pub) = 0;
   end Delivered;
   function Never return Boolean is (False);
   function Unsubscribed return Boolean is (Request_Of (Sub) = Idle);

   procedure Wait_Connected is new Run_For (Both_Connected);
   procedure Wait_Granted is new Run_For (Granted);
   procedure Wait_Delivered is new Run_For (Delivered);
   procedure Idle_For is new Run_For (Never);
   procedure Wait_Unsubscribed is new Run_For (Unsubscribed);
begin
   if Broker = null and then Is_Executable_File ("/usr/sbin/mosquitto") then
      Broker := new String'("/usr/sbin/mosquitto");
   end if;
   if Broker = null then
      Put_Line ("SKIPPED: no mosquitto executable on PATH or in /usr/sbin");
      return;
   end if;

   declare
      F : File_Type;
   begin
      Create (F, Out_File, Config);
      Put_Line (F, "listener" & Port_Image & " 127.0.0.1");
      Put_Line (F, "allow_anonymous true");
      Close (F);
   end;
   Pid := Non_Blocking_Spawn
     (Broker.all, [new String'("-c"), new String'(Config)]);

   --  Wait for the broker to listen
   for Try in 1 .. 100 loop
      Connect (Sub_Stream, Port, Done);
      exit when Done;
      delay 0.05;
   end loop;
   Check ("mosquitto listens on port" & Port_Image, Done);
   if Done then
      Connect (Pub_Stream, Port, Done);

      Connect (Sub, Sub_Stream, "keel-sub", (Keep_Alive_S => 2, others => <>),
               Now, St);
      Connect (Pub, Pub_Stream, "keel-pub", (Keep_Alive_S => 2, others => <>),
               Now, St);
      Wait_Connected (5.0, Done);
      Check ("both clients connect (CONNACK 0)", Done);

      Subscribe (Sub, Sub_Stream, "keel/interop/#", At_Least_Once, Now, St);
      Wait_Granted (5.0, Done);
      Check ("SUBSCRIBE at QoS 1 granted QoS 1", Done);

      Publish (Pub, Pub_Stream, "keel/interop/temp", Bytes ("21.5"),
               At_Most_Once, False, Now, St);
      Check ("PUBLISH at QoS 0 queued", St = Ok);
      Publish (Pub, Pub_Stream, "keel/interop/temp", Bytes ("22.0"),
               At_Least_Once, False, Now, St);
      Check ("PUBLISH at QoS 1 queued", St = Ok and then Pending_Of (Pub) = 1);
      Wait_Delivered (5.0, Done);
      Check ("the subscriber gets both at their QoS; PUBACK clears the"
             & " publisher's", Done and then Received = 2);

      Idle_For (5.0, Done);
      Check ("5 s idle with keep-alive 2 s: pings answered, still connected",
             Both_Connected);

      Unsubscribe (Sub, Sub_Stream, "keel/interop/#", Now, St);
      Wait_Unsubscribed (5.0, Done);
      Check ("UNSUBSCRIBE acknowledged", Done);

      Disconnect (Sub, Sub_Stream, Now, St);
      Disconnect (Pub, Pub_Stream, Now, St);
      Check ("DISCONNECT", State_Of (Sub) = Disconnected
             and then State_Of (Pub) = Disconnected);
      Close (Sub_Stream);
      Close (Pub_Stream);

      --  MQTT 5.0 on the same broker
      declare
         Sub5 : Client (V_5, 512, 512, 4);
         Pub5 : Client (V_5, 512, 512, 4);
         Sub5_Stream, Pub5_Stream : Socket_Stream;
         Got0, Got1 : Boolean := False;
         Recv : Natural := 0;

         function Both5 return Boolean is
           (State_Of (Sub5) = Connected
            and then State_Of (Pub5) = Connected);
         function Granted5 return Boolean is
           (Request_Of (Sub5) = Granted_At_Least_Once);
         function Delivered5 return Boolean is
            TF, TL, PF, PL : Natural;
            Found : Boolean;
         begin
            Next (Sub5, TF, TL, PF, PL, Found);
            if Found then
               if Text_Of (Sub5, PF, PL) = "v5-0"
                 and then Level_Of (Sub5) = At_Most_Once
               then
                  Got0 := True;
               elsif Text_Of (Sub5, PF, PL) = "v5-1"
                 and then Level_Of (Sub5) = At_Least_Once
               then
                  Got1 := True;
               end if;
               Recv := Recv + 1;
               Release (Sub5);
            end if;
            return Got0 and then Got1 and then Pending_Of (Pub5) = 0;
         end Delivered5;
         procedure Wait5
           (Seconds : Duration; Result : out Boolean; Mode : Natural)
         is
            Deadline : constant Ada.Real_Time.Time :=
              Clock + To_Time_Span (Seconds);
            S1, S2 : Net_Status;
         begin
            loop
               Step (Sub5, Sub5_Stream, Now, S1);
               Step (Pub5, Pub5_Stream, Now, S2);
               case Mode is
                  when 1 => Result := Both5;
                  when 2 => Result := Granted5;
                  when others => Result := Delivered5;
               end case;
               exit when Result or else Clock > Deadline;
               delay 0.01;
            end loop;
         end Wait5;
      begin
         Connect (Sub5_Stream, Port, Done);
         Connect (Pub5_Stream, Port, Done);
         Connect (Sub5, Sub5_Stream, "keel-sub5",
                  (Keep_Alive_S => 2, others => <>), Now, St);
         Connect (Pub5, Pub5_Stream, "keel-pub5",
                  (Keep_Alive_S => 2, others => <>), Now, St);
         Wait5 (5.0, Done, 1);
         Check ("MQTT 5: both clients connect", Done);
         Subscribe (Sub5, Sub5_Stream, "keel/v5/#", At_Least_Once, Now, St);
         Wait5 (5.0, Done, 2);
         Check ("MQTT 5: SUBSCRIBE granted QoS 1", Done);
         Publish (Pub5, Pub5_Stream, "keel/v5/temp", Bytes ("v5-0"),
                  At_Most_Once, False, Now, St);
         Publish (Pub5, Pub5_Stream, "keel/v5/temp", Bytes ("v5-1"),
                  At_Least_Once, False, Now, St);
         Wait5 (5.0, Done, 3);
         Check ("MQTT 5: subscriber gets QoS 0 and 1",
                Done and then Recv = 2);
         Disconnect (Sub5, Sub5_Stream, Now, St);
         Disconnect (Pub5, Pub5_Stream, Now, St);
         Check ("MQTT 5: DISCONNECT",
                State_Of (Sub5) = Disconnected
                and then State_Of (Pub5) = Disconnected);
         Close (Sub5_Stream);
         Close (Pub5_Stream);
      end;
   end if;

   Kill (Pid, Hard_Kill => True);
   declare
      Ignored : Boolean;
   begin
      Delete_File (Config, Ignored);
   end;
   Put_Line (Natural'Image (Passed) & " passed," & Natural'Image (Failed)
             & " failed");
   if Failed > 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Mqtt_Interop;
