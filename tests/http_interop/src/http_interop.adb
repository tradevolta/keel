--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.HTTP against Python's http.server on this machine: GET a
--  small file with Content-Length, and a missing path (404). Without
--  python3 it says so and passes, so CI has it.
with Ada.Text_IO;      use Ada.Text_IO;
with Ada.Command_Line;
with Ada.Real_Time;    use Ada.Real_Time;
with Ada.Directories;
with GNAT.OS_Lib;      use GNAT.OS_Lib;
with Keel.Net;         use Keel.Net;
with Keel.Net.HTTP;    use Keel.Net.HTTP;
with Socket_Streams;   use Socket_Streams;

procedure Http_Interop is
   Passed, Failed : Natural := 0;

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

   function Text (B : Byte_Array) return String is
      R : String (1 .. B'Length);
   begin
      for I in R'Range loop
         R (I) := Character'Val (B (B'First + I - 1));
      end loop;
      return R;
   end Text;

   Python : String_Access := Locate_Exec_On_Path ("python3");
   Port : constant Natural := Free_Port;
   Port_Image : constant String := Natural'Image (Port);
   Dir : constant String :=
     "/tmp/keel-http-interop-" & Port_Image (2 .. Port_Image'Last);
   Pid : Process_Id;
   Stream : Socket_Stream;
   C : Client (Rx_Size => 1024, Tx_Size => 512);
   St : Net_Status;
   Done : Boolean;
   Body_Out : String (1 .. 4096);
   Body_Last : Natural := 0;

   procedure Collect (Seconds : Duration) is
      Deadline : constant Ada.Real_Time.Time :=
        Clock + To_Time_Span (Seconds);
      First, Last : Natural;
      Found : Boolean;
   begin
      loop
         Step (C, Stream, St);
         Next_Body (C, First, Last, Found);
         if Found then
            declare
               Piece : constant Byte_Array := Data_Of (C, First, Last);
            begin
               if Body_Last + Piece'Length <= Body_Out'Last then
                  Body_Out (Body_Last + 1 .. Body_Last + Piece'Length) :=
                    Text (Piece);
                  Body_Last := Body_Last + Piece'Length;
               end if;
            end;
            Release (C);
         end if;
         exit when State_Of (C) = Keel.Net.HTTP.Complete
           or else State_Of (C) = Keel.Net.HTTP.Failed
           or else Clock > Deadline;
         delay 0.01;
      end loop;
   end Collect;
begin
   if Python = null then
      Put_Line ("SKIPPED: no python3 executable on PATH");
      return;
   end if;

   Ada.Directories.Create_Path (Dir);
   declare
      F : File_Type;
   begin
      Create (F, Out_File, Dir & "/hello.txt");
      Put_Line (F, "hello-keel");
      Close (F);
   end;

   Pid := Non_Blocking_Spawn
     (Python.all,
      [new String'("-m"), new String'("http.server"),
       new String'(Port_Image (2 .. Port_Image'Last)),
       new String'("--bind"), new String'("127.0.0.1"),
       new String'("--directory"), new String'(Dir)]);

   for Try in 1 .. 100 loop
      Connect (Stream, Port, Done);
      exit when Done;
      delay 0.05;
   end loop;
   Check ("http.server listens on port" & Port_Image, Done);
   if Done then
      Start (C, Stream, GET, "127.0.0.1", "/hello.txt", St);
      Check ("GET /hello.txt started", St = Ok);
      Collect (5.0);
      Check ("GET /hello.txt is 200 with the file",
             State_Of (C) = Keel.Net.HTTP.Complete
             and then Status_Code_Of (C) = 200
             and then Body_Last >= 10
             and then Body_Out (1 .. 10) = "hello-keel");
      Close (Stream);

      Reset (C);
      Body_Last := 0;
      Connect (Stream, Port, Done);
      Start (C, Stream, GET, "127.0.0.1", "/missing.txt", St);
      Collect (5.0);
      Check ("GET /missing.txt is 404",
             (State_Of (C) = Keel.Net.HTTP.Complete
              or else State_Of (C) = Keel.Net.HTTP.Failed)
             and then Status_Code_Of (C) = 404);
      Close (Stream);
   end if;

   Kill (Pid, Hard_Kill => True);
   Ada.Directories.Delete_Tree (Dir);
   Put_Line (Natural'Image (Passed) & " passed," & Natural'Image (Failed)
             & " failed");
   if Failed > 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Http_Interop;
