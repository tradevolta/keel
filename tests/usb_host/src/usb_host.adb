--  SPDX-License-Identifier: Apache-2.0
--  Vol 2 Chapter 3 on the host: the macro pad's USB device, the
--  book's own Pad_USB over a model controller, enumerated the way
--  Linux enumerates a full-speed device; then its serial port and
--  keyboard used, and bad requests sent. Every transfer goes to
--  capture/macro_pad.pcap, which tshark decodes when installed.
with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Text_IO;          use Ada.Text_IO;
with GNAT.OS_Lib;
with Interfaces;           use Interfaces;
with Keel;                 use Keel;
with Keel.USB;             use Keel.USB;
with Keel.USB.Device;      use Keel.USB.Device;
with Keel.USB.Device.CDC_ACM;
with Keel.GPIO;            use Keel.GPIO;
with Keel.USB.Device.HID;  use Keel.USB.Device.HID;
with Pad_Descriptors;      use Pad_Descriptors;
with Macros;
with Pad_USB;              use Pad_USB;
with Test_Bench;           use Test_Bench;
with USB_Capture;
with USB_Model;

procedure USB_Host is
   package CDC renames Keel.USB.Device.CDC_ACM;
   package M renames USB_Model;
   use type M.Result;
   subtype Result is M.Result;
   Ack     : constant Result := M.Ack;
   Stalled : constant Result := M.Stalled;

   Failures : Natural := 0;

   procedure Check (Name : String; OK : Boolean) is
   begin
      Put_Line ((if OK then "ok: " else "FAIL: ") & Name);
      if not OK then
         Failures := Failures + 1;
      end if;
   end Check;

   function Img (N : Integer) return String is
      S : constant String := N'Image;
   begin
      return (if N < 0 then S else S (S'First + 1 .. S'Last));
   end Img;

   function Hex (B : Byte) return String is
      H : constant String := "0123456789abcdef";
   begin
      return H (Natural (B / 16) + 1) & H (Natural (B mod 16) + 1);
   end Hex;

   function Hex (D : Byte_Array) return String is
      S : String (1 .. 3 * D'Length);
      P : Positive := 1;
   begin
      for B of D loop
         S (P .. P + 2) := Hex (B) & ' ';
         P := P + 3;
      end loop;
      return S (1 .. S'Last - 1);
   end Hex;

   --  A control transfer from the host, captured
   procedure Request
     (S      : Setup_Packet;
      Data   : Byte_Array;
      Back   : out Byte_Array;
      Last   : out Integer;
      Answer : out Result)
   is
      From : constant Device_Address := M.Address_Of (Model);
   begin
      M.Control
        (Model, Pad_USB.Poll'Access, S, Data, Back, Last, Answer);
      USB_Capture.Control
        (From, Encode (S),
         (if S.To_Host then Back (Back'First .. Last) else Data),
         Answer = Stalled);
   end Request;

   No_Data : constant Byte_Array (1 .. 0) := [];
   Back    : Byte_Array (0 .. 1023);
   Last    : Integer;
   Answer  : Result;

   function Got return Byte_Array is (Back (0 .. Last));

   procedure Ask_Descriptor
     (Kind : Byte; Index : Byte; Length : Word;
      Language : Word := 0; Target : Recipient := To_Device) is
   begin
      Request
        ((To_Host => True, Target => Target,
          Request => Get_Descriptor,
          Value => To_Word (Index, Kind), Index => Language,
          Length => Length, others => <>),
         No_Data, Back, Last, Answer);
   end Ask_Descriptor;

   procedure Standard_Out
     (Request_Code : Byte; Value : Word; Index : Word := 0;
      Target : Recipient := To_Device) is
   begin
      Request
        ((Target => Target, Request => Request_Code, Value => Value,
          Index => Index, others => <>),
         No_Data, Back, Last, Answer);
   end Standard_Out;

   procedure Class_Out
     (Request_Code : Byte; Value : Word; Interface_Number : Byte;
      Data : Byte_Array := No_Data) is
   begin
      Request
        ((Kind => Class, Target => To_Interface,
          Request => Request_Code, Value => Value,
          Index => Word (Interface_Number),
          Length => Data'Length, others => <>),
         Data, Back, Last, Answer);
   end Class_Out;

   --  The string descriptor's text, ASCII only
   function Text_Of (D : Byte_Array) return String is
      S : String (1 .. D'Length / 2) := [others => ' '];
      N : Natural := 0;
   begin
      for I in 1 .. (Natural (D (D'First)) - 2) / 2 loop
         N := N + 1;
         S (N) := Character'Val (D (D'First + 2 * I));
      end loop;
      return S (1 .. N);
   end Text_Of;

   --  Bulk and interrupt packets, captured
   procedure Read_From
     (E : Endpoint; Kind : Transfer_Type; Data : out Byte_Array;
      Last : out Integer; Got : out Boolean) is
   begin
      M.Read_Packet (Model, E.Number, Data, Last, Got);
      if Got then
         USB_Capture.Packet
           (M.Address_Of (Model), E, Kind, Data (Data'First .. Last));
      end if;
   end Read_From;

   procedure Write_To
     (E : Endpoint; Data : Byte_Array; Accepted : out Boolean) is
   begin
      M.Write_Packet (Model, E.Number, Data, Accepted);
      if Accepted then
         USB_Capture.Packet (M.Address_Of (Model), E, Bulk, Data);
      end if;
   end Write_To;

   function To_Bytes (S : String) return Byte_Array is
      B : Byte_Array (0 .. S'Length - 1);
   begin
      for I in S'Range loop
         B (I - S'First) := Character'Pos (S (I));
      end loop;
      return B;
   end To_Bytes;

   Stat : Status;
   Dir  : constant String := "capture";

   --  How many times Pattern is in the file
   function Count_In (Path, Pattern : String) return Natural is
      F : File_Type;
      N : Natural := 0;
   begin
      Open (F, In_File, Path);
      while not End_Of_File (F) loop
         N := N + Ada.Strings.Fixed.Count (Get_Line (F), Pattern);
      end loop;
      Close (F);
      return N;
   end Count_In;

   --  tshark's decode of the capture: the descriptors and the
   --  keyboard reports, as Wireshark reads them on a real host
   procedure Decode_Capture is
      use GNAT.OS_Lib;
      Tshark : String_Access := Locate_Exec_On_Path ("tshark");
      Path   : constant String := Dir & "/tshark.txt";
      Args   : Argument_List :=
        [new String'("-r"), new String'(Dir & "/macro_pad.pcap"),
         new String'("-V")];
      OK     : Boolean;
      Code   : Integer;
   begin
      if Tshark in null then
         Put_Line ("-- tshark not installed: decode skipped");
         return;
      end if;
      Put_Line ("-- the capture, as tshark decodes it");
      Spawn (Tshark.all, Args, Path, OK, Code);
      Free (Tshark);
      for A of Args loop
         Free (A);
      end loop;
      Check ("tshark reads " & Dir & "/macro_pad.pcap",
             OK and then Code = 0);
      if not (OK and then Code = 0) then
         return;
      end if;
      Check ("idVendor 0x1209, idProduct: pid.codes Test PID (0x0001)",
             Count_In (Path, "idVendor: Generic (0x1209)") > 0
             and then Count_In (Path,
                                "idProduct: pid.codes Test PID") > 0);
      Check ("an interface association, then CDC, CDC-Data and HID"
             & " interfaces",
             Count_In (Path, "INTERFACE ASSOCIATION DESCRIPTOR") > 0
             and then Count_In (Path, "class Communications") > 0
             and then Count_In (Path, "class CDC-Data") > 0
             and then Count_In (Path, "class HID") > 0);
      Check ("SET LINE CODING decoded 4 times; to interface 3, not",
             Count_In (Path, "Request Code: SET LINE CODING") = 4);
      --  c twice: once from Press, once from macro key 1
      Check ("the reports: c twice, h, i, 1; Control 2, Shift 2",
             Count_In (Path, "Usage: Keyboard c and C") = 2
             and then Count_In (Path, "Usage: Keyboard h and H") = 1
             and then Count_In (Path, "Usage: Keyboard i and I") = 1
             and then Count_In (Path, "Usage: Keyboard 1 and !") = 1
             and then Count_In (Path, "LeftControl (0xe0): DOWN") = 2
             and then Count_In (Path, "LeftShift (0xe1): DOWN") = 2);
   end Decode_Capture;
begin
   if not Ada.Directories.Exists (Dir) then
      Ada.Directories.Create_Directory (Dir);
   end if;
   USB_Capture.Create (Dir & "/macro_pad.pcap");

   Put_Line ("-- start");
   Refuse_Open := True;
   Pad_USB.Start (Stat);
   Check ("a controller that fails to open: no pull-up",
          Stat = Not_Supported and then not M.Connected (Model));
   Refuse_Open := False;
   Pad_USB.Start (Stat);
   Check ("Start: D+ pulled up, the host sees a device",
          Stat = Ok and then M.Connected (Model));

   Put_Line ("-- enumeration, as Linux does it");
   M.Bus_Reset (Model);
   Ask_Descriptor (Device_Type, 0, 64);
   Check ("GET_DESCRIPTOR device, 64 asked, address 0: 18 bytes,"
          & " 1 packet",
          Answer = Ack and then Last = 17
          and then M.Packets_Of_Last_Transfer (Model) = 1);
   Put_Line ("   device: " & Hex (Got));
   Check ("the device descriptor's bytes",
          Got = [16#12#, 16#01#, 16#00#, 16#02#, 16#EF#, 16#02#,
                 16#01#, 16#40#, 16#09#, 16#12#, 16#01#, 16#00#,
                 16#50#, 16#00#, 16#01#, 16#02#, 16#03#, 16#01#]);
   M.Bus_Reset (Model);
   Standard_Out (Set_Address, 5);
   Check ("SET_ADDRESS 5: answered at 0, address 5 after the status",
          Answer = Ack and then M.Address_Of (Model) = 5
          and then Device_Stack.State = Addressed);
   Ask_Descriptor (Device_Type, 0, 18);
   Check ("GET_DESCRIPTOR device at address 5: 18 bytes",
          Answer = Ack and then Last = 17);
   Ask_Descriptor (Qualifier_Type, 0, 10);
   Check ("GET_DESCRIPTOR device qualifier: stall, full speed only",
          Answer = Stalled);
   Ask_Descriptor (Configuration_Type, 0, 9);
   Check ("GET_DESCRIPTOR configuration, 9 asked: the header",
          Answer = Ack and then Last = 8);
   Put_Line ("   header: " & Hex (Got));
   Check ("wTotalLength 100, 3 interfaces, bus powered, 100 mA",
          Got = [9, 2, 100, 0, 3, 1, 0, 16#80#, 50]);
   Ask_Descriptor (Configuration_Type, 0, 100);
   Check ("GET_DESCRIPTOR configuration, 100 asked: 100 bytes in"
          & " 64 + 36",
          Answer = Ack and then Last = 99
          and then M.Packets_Of_Last_Transfer (Model) = 2);
   declare
      Whole : constant Byte_Array := Got;
      P     : Natural := 0;
   begin
      Put_Line ("   configuration, one descriptor a line:");
      while P < Whole'Length loop
         Put_Line
           ("   " & Hex (Whole (P .. P + Natural (Whole (P)) - 1)));
         P := P + Natural (Whole (P));
      end loop;
      Check ("the descriptors' lengths add up to wTotalLength",
             P = 100);
   end;
   Ask_Descriptor (Configuration_Type, 0, 255);
   Check ("255 asked: still 100, short packet ends it, no ZLP",
          Answer = Ack and then Last = 99
          and then M.Packets_Of_Last_Transfer (Model) = 2);
   Ask_Descriptor (String_Type, 0, 255);
   Check ("string 0: one language, US English 0409h",
          Answer = Ack and then Got = [4, 3, 16#09#, 16#04#]);
   declare
      function Want (I : Positive) return String is
        (case I is
            when 1 => "Keel",
            when 2 => "Keel macro pad",
            when 3 => "V2CH03-0001",
            when 4 => "keelsh console",
            when others => "macro keys");
   begin
      for I in 1 .. 5 loop
         Ask_Descriptor (String_Type, Byte (I), 255, 16#0409#);
         Check ("string" & I'Image & ": """ & Text_Of (Got) & """",
                Answer = Ack and then Text_Of (Got) = Want (I)
                and then Natural (Back (0)) = Last + 1);
      end loop;
   end;
   Ask_Descriptor (String_Type, 6, 255, 16#0409#);
   Check ("string 6, which doesn't exist: stall", Answer = Stalled);
   Ask_Descriptor (String_Type, 2, 8, 16#0409#);
   Check ("string 2, 8 asked: 8 bytes, the first 3 letters",
          Answer = Ack and then Last = 7);
   Standard_Out (Set_Configuration, 1);
   Check ("SET_CONFIGURATION 1: configured",
          Answer = Ack and then Device_Stack.State = Configured
          and then Device_Stack.Configuration = 1);
   Check ("endpoints 01h, 81h, 82h and 83h open",
          M.Is_Open (Model, Console_Out)
          and then M.Is_Open (Model, Console_In)
          and then M.Is_Open (Model, Keys_In)
          and then M.Is_Open (Model, Notify_In));
   Request ((To_Host => True, Request => Get_Configuration,
             Length => 1, others => <>), No_Data, Back, Last, Answer);
   Check ("GET_CONFIGURATION: 1", Answer = Ack and then Got = [1]);

   Put_Line ("-- the serial port, as a terminal opens it");
   Check ("before the terminal: the port is closed",
          not Console.Is_Open);
   Class_Out (CDC.Set_Control_Line_State, 3, 0);
   Check ("SET_CONTROL_LINE_STATE 3: DTR and RTS, the port is open",
          Answer = Ack and then Console.Is_Open
          and then Console.Lines.RTS);
   Class_Out (CDC.Set_Line_Coding, 0, 0,
              [16#00#, 16#C2#, 16#01#, 16#00#, 0, 0, 8]);
   Check ("SET_LINE_CODING 115200 8N1",
          Answer = Ack and then Console.Coding.Rate = 115_200
          and then Console.Coding.Bits = 8);
   Class_Out (CDC.Set_Line_Coding, 0, 0,
              [16#80#, 16#25#, 0, 0, 2, 2, 7]);
   Request ((To_Host => True, Kind => Class, Target => To_Interface,
             Request => CDC.Get_Line_Coding, Length => 7,
             others => <>), No_Data, Back, Last, Answer);
   Check ("SET_LINE_CODING 9600 7E2; GET_LINE_CODING: "
          & Hex (Got),
          Answer = Ack and then Got = [16#80#, 16#25#, 0, 0, 2, 2, 7]);
   Class_Out (CDC.Set_Line_Coding, 0, 0,
              [16#00#, 16#C2#, 16#01#, 16#00#, 0, 0, 9]);
   Check ("SET_LINE_CODING with 9 data bits: kept 9600 7E2",
          Answer = Ack and then Console.Coding.Rate = 9_600);
   Class_Out (CDC.Set_Line_Coding, 0, 3,
              [16#00#, 16#C2#, 16#01#, 16#00#, 0, 0, 8]);
   Check ("SET_LINE_CODING to interface 3: stall", Answer = Stalled);
   Class_Out (CDC.Set_Line_Coding, 0, 0,
              [16#00#, 16#C2#, 16#01#, 16#00#, 0, 0, 8]);

   declare
      Packet : Byte_Array (0 .. 63);
      Final  : Integer;
      Took   : Boolean;
      Sizes  : String (1 .. 80);
      Used   : Natural := 0;
      Ch     : Character;
      Have   : Boolean;
      Typed  : String (1 .. 16);
      Count  : Natural := 0;
      OK     : Boolean;

      --  Every packet the host can read now, sizes noted
      procedure Drain is
      begin
         Used := 0;
         for Try in 1 .. 40 loop
            Pad_USB.Poll;
            Read_From (Console_In, Bulk, Packet, Final, Took);
            if Took then
               declare
                  N : constant String := Img (Final + 1) & " ";
               begin
                  Sizes (Used + 1 .. Used + N'Length) := N;
                  Used := Used + N'Length;
               end;
            end if;
         end loop;
      end Drain;
   begin
      Console.Write ("keelsh> ");
      Pad_USB.Poll;
      Read_From (Console_In, Bulk, Packet, Final, Took);
      Check ("the device writes ""keelsh> "": one packet of 8",
             Took and then Final = 7
             and then Packet (0 .. 7) = To_Bytes ("keelsh> "));
      Write_To (Console_Out, To_Bytes ("help" & ASCII.CR), OK);
      Pad_USB.Poll;
      loop
         Console.Read (Ch, Have);
         exit when not Have;
         Count := Count + 1;
         Typed (Count) := Ch;
      end loop;
      Check ("the host types ""help"" and Enter: the device reads it",
             OK and then Typed (1 .. Count) = "help" & ASCII.CR);
      Console.Write ([1 .. 200 => 'x']);
      Drain;
      Check ("200 bytes from the device: packets of "
             & Sizes (1 .. Used), Sizes (1 .. Used) = "64 64 64 8 ");
      Console.Write ([1 .. 64 => 'y']);
      Drain;
      Check ("exactly 64: a full packet, then a zero-length one: "
             & Sizes (1 .. Used), Sizes (1 .. Used) = "64 0 ");

      Count := 0;
      for I in 1 .. 20 loop
         Write_To (Console_Out, [0 .. 63 => Character'Pos ('z')], OK);
         exit when not OK;
         Count := Count + 1;
         Pad_USB.Poll;
      end loop;
      Check ("the host sends, the device reads nothing:"
             & Count'Image & " packets, NAK", Count = 16);
      for I in 1 .. 64 loop
         Console.Read (Ch, Have);
      end loop;
      Pad_USB.Poll;
      Write_To (Console_Out, [0 .. 63 => Character'Pos ('z')], OK);
      Check ("the device reads 64: the next packet goes in", OK);
      loop
         Console.Read (Ch, Have);
         exit when not Have;
      end loop;
      Pad_USB.Poll;

      Class_Out (CDC.Set_Control_Line_State, 0, 0);
      declare
         Before : constant Natural := Console.Statistics.Dropped;
      begin
         Console.Write ([1 .. 2000 => 'q']);
         Check ("DTR dropped, 2000 written: 1024 kept,"
                & Natural'Image (Console.Statistics.Dropped - Before)
                & " dropped, no wait",
                not Console.Is_Open
                and then Console.Statistics.Dropped - Before = 976);
      end;
      Drain;
      Class_Out (CDC.Set_Control_Line_State, 3, 0);
   end;

   Put_Line ("-- the keyboard, as usbhid binds it");
   Class_Out (Set_Idle, 0, 2);
   Check ("SET_IDLE 0: reports only on change",
          Answer = Ack and then Keys.Idle_Rate = 0);
   Ask_Descriptor (HID_Type, 0, 9, 2, To_Interface);
   Check ("GET_DESCRIPTOR HID: " & Hex (Got),
          Answer = Ack
          and then Got = [9, 16#21#, 16#11#, 1, 0, 1, 16#22#, 63, 0]);
   Ask_Descriptor (Report_Type, 0, 63, 2, To_Interface);
   Check ("GET_DESCRIPTOR report: the 63 bytes of HID 1.11, E.6",
          Answer = Ack and then Got = Keyboard_Report);
   declare
      F : File_Type;
   begin
      --  In hid-recorder's format, which hid-decode reads
      Create (F, Out_File, Dir & "/report_descriptor.hid");
      Put_Line (F, "R: 63 " & Hex (Got));
      Close (F);
   end;
   Class_Out (Set_Report, 16#0200#, 2, [2]);
   Check ("SET_REPORT output 02h: Caps Lock on",
          Answer = Ack and then Keys.Lights.Caps_Lock
          and then not Keys.Lights.Num_Lock);
   Class_Out (Set_Protocol, 0, 2);
   Request ((To_Host => True, Kind => Class, Target => To_Interface,
             Request => Get_Protocol, Index => 2, Length => 1,
             others => <>), No_Data, Back, Last, Answer);
   Check ("SET_PROTOCOL 0, GET_PROTOCOL: 0, boot",
          Answer = Ack and then Got = [0]);
   Class_Out (Set_Protocol, 1, 2);

   declare
      Report : Byte_Array (0 .. 7);
      Final  : Integer;
      Took   : Boolean;
      Queued : Boolean;
      Count  : Natural;
      Seen   : String (1 .. 400);
      Used   : Natural := 0;

      --  Every report the host can read now, one hex line each
      procedure Collect is
      begin
         Used := 0;
         for Try in 1 .. 40 loop
            Pad_USB.Poll;
            Read_From (Keys_In, Interrupt, Report, Final, Took);
            if Took then
               declare
                  Line : constant String :=
                    Hex (Report (0 .. Final)) & ASCII.LF;
               begin
                  Seen (Used + 1 .. Used + Line'Length) := Line;
                  Used := Used + Line'Length;
               end;
            end if;
         end loop;
      end Collect;
   begin
      Keys.Press ([Left_Ctrl => True, others => False],
                  Key_Named ("c"), Queued);
      Collect;
      Put (Seen (1 .. Used));
      Check ("ctrl+c: 01h with 06h down, then every key up",
             Queued and then Seen (1 .. Used) =
               "01 00 06 00 00 00 00 00" & ASCII.LF
               & "00 00 00 00 00 00 00 00" & ASCII.LF);
      Keys.Type_Text ("Hi!", Count);
      Collect;
      Put (Seen (1 .. Used));
      Check ("""Hi!"": shift+h, i, shift+1, each let go",
             Count = 3 and then Used = 6 * 24 and then Seen (1 .. 24) =
               "02 00 0b 00 00 00 00 00" & ASCII.LF);
      Keys.Type_Text ([Character'Val (16#E9#)], Count);
      Collect;
      Check ("a character no key types (an e acute) is skipped",
             Count = 1 and then Used = 0);
   end;

   Put_Line ("-- the macro keys");
   declare
      M      : Macros.Macro;
      OK     : Boolean;
      Report : Byte_Array (0 .. 7);
      Final  : Integer;
      Took   : Boolean;
      Up     : constant Macros.Levels := [others => High];
      One    : constant Macros.Levels := [Low, High, High, High];
      Reads  : Natural := 0;
      First  : Byte_Array (0 .. 7) := [others => 0];
   begin
      Macros.Parse_Chord ("Ctrl+Shift+T", M, OK);
      Check ("""Ctrl+Shift+T"": ctrl and shift, key 17h",
             OK and then M.Key = 16#17#
             and then M.Mods (Left_Ctrl) and then M.Mods (Left_Shift)
             and then not M.Mods (Left_Alt));
      Macros.Parse_Chord ("f5", M, OK);
      Check ("""f5"": no modifiers, key 3Eh",
             OK and then M.Key = 16#3E# and then M.Mods = No_Modifiers);
      Macros.Parse_Chord ("hyper+x", M, OK);
      Check ("""hyper+x"": not a chord", not OK);
      Macros.Parse_Chord ("ctrl+", M, OK);
      Check ("""ctrl+"": not a chord", not OK);
      Check ("defaults: " & Macros.Image (Macros.Get (1)) & ", "
             & Macros.Image (Macros.Get (4)),
             Macros.Image (Macros.Get (1)) = "ctrl+c"
             and then Macros.Image (Macros.Get (4))
                      = "type ""Hello from Keel""");

      --  A bouncing contact: four samples low, then one high
      for Ms in 1 .. 20 loop
         Macros.Sample ((if Ms mod 5 = 0 then Up else One));
      end loop;
      Check ("button 1 bouncing, never 5 ms low: no press",
             Macros.Presses (1) = 0);
      for Ms in 1 .. 5 loop
         Macros.Sample (One);
      end loop;
      for Try in 1 .. 10 loop
         Pad_USB.Poll;
         Read_From (Keys_In, Interrupt, Report, Final, Took);
         if Took then
            Reads := Reads + 1;
            if Reads = 1 then
               First := Report;
            end if;
         end if;
      end loop;
      Check ("held 5 ms: one press, " & Hex (First (0 .. 2)),
             Macros.Presses (1) = 1 and then Reads = 2
             and then First (0 .. 2) = [1, 0, 6]);
      for Ms in 1 .. 50 loop
         Macros.Sample (One);
      end loop;
      Check ("held 50 ms more: still one press",
             Macros.Presses (1) = 1 and then Macros.Is_Down (1));
      for Ms in 1 .. 5 loop
         Macros.Sample (Up);
      end loop;
      Check ("let go: up again", not Macros.Is_Down (1));
   end;

   Put_Line ("-- requests a device must refuse");
   Standard_Out (Set_Address, 200);
   Check ("SET_ADDRESS 200: stall", Answer = Stalled);
   Standard_Out (Set_Configuration, 2);
   Check ("SET_CONFIGURATION 2: stall, still configured",
          Answer = Stalled and then Device_Stack.Configuration = 1);
   Ask_Descriptor (Configuration_Type, 1, 9);
   Check ("GET_DESCRIPTOR configuration 1 (the second): stall",
          Answer = Stalled);
   Request ((To_Host => True, Kind => Vendor, Request => 16#42#,
             Length => 4, others => <>), No_Data, Back, Last, Answer);
   Check ("a vendor request: stall", Answer = Stalled);
   Request ((To_Host => True, Request => Get_Status, Length => 2,
             others => <>), No_Data, Back, Last, Answer);
   Check ("GET_STATUS device: 00 00, bus powered, no wakeup",
          Answer = Ack and then Got = [0, 0]);
   Standard_Out (Set_Feature, Endpoint_Halt, 16#81#, To_Endpoint);
   Check ("SET_FEATURE halt on 81h: stalled",
          Answer = Ack and then M.Is_Stalled (Model, Console_In));
   Request ((To_Host => True, Target => To_Endpoint,
             Request => Get_Status, Index => 16#81#, Length => 2,
             others => <>), No_Data, Back, Last, Answer);
   Check ("GET_STATUS 81h: 01 00, halted",
          Answer = Ack and then Got = [1, 0]);
   Standard_Out (Clear_Feature, Endpoint_Halt, 16#81#, To_Endpoint);
   Check ("CLEAR_FEATURE halt on 81h: running again",
          Answer = Ack and then not M.Is_Stalled (Model, Console_In));
   Standard_Out (Set_Feature, Endpoint_Halt, 16#84#, To_Endpoint);
   Check ("SET_FEATURE halt on 84h, not in the configuration: stall",
          Answer = Stalled);
   Request ((To_Host => True, Target => To_Interface,
             Request => Get_Interface, Index => 2, Length => 1,
             others => <>), No_Data, Back, Last, Answer);
   Check ("GET_INTERFACE 2: alternate setting 0",
          Answer = Ack and then Got = [0]);
   Request ((To_Host => True, Target => To_Interface,
             Request => Get_Interface, Index => 3, Length => 1,
             others => <>), No_Data, Back, Last, Answer);
   Check ("GET_INTERFACE 3, which doesn't exist: stall",
          Answer = Stalled);

   declare
      H    : Device_Stack.History_List;
      Kept : Natural;
      S    : constant Device_Stack.Counts := Device_Stack.Statistics;
   begin
      Device_Stack.Recent (H, Kept);
      Check ("history: the last 32 requests, newest "
             & Hex (H (Kept).Packet),
             Kept = 32 and then H (Kept).Stalled
             and then H (Kept).Packet (1) = Get_Interface);
      Put_Line ("   resets" & S.Resets'Image & ", setups"
                & S.Setups'Image & ", stalls" & S.Stalls'Image);
      Check ("2 resets counted, every stall counted",
             S.Resets = 2 and then S.Stalls = 9);
   end;

   Put_Line ("-- unplugged and back: a bus reset");
   M.Bus_Reset (Model);
   Pad_USB.Poll;
   Check ("after a reset: default state, address 0, port closed",
          Device_Stack.State = Default and then Device_Stack.Address = 0
          and then not Console.Is_Open
          and then not M.Is_Open (Model, Console_In));
   Ask_Descriptor (Device_Type, 0, 64);
   Check ("and it enumerates again", Answer = Ack and then Last = 17);

   USB_Capture.Close;
   Decode_Capture;

   if Failures = 0 then
      Put_Line ("usb_host: all passed");
   else
      Put_Line ("usb_host:" & Failures'Image & " FAILED");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end USB_Host;
