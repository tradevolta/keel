--  SPDX-License-Identifier: Apache-2.0
with Commands;                use Commands;
with Console_Shell;           use Console_Shell;
with Keel;                    use Keel;
with Keel.CLI.Words;          use Keel.CLI.Words;
with Keel.USB;                use Keel.USB;
with Keel.USB.Device;         use Keel.USB.Device;
with Keel.USB.Device.CDC_ACM; use Keel.USB.Device.CDC_ACM;
with Keel.USB.Device.HID;     use Keel.USB.Device.HID;
with Macros;                  use Macros;
with Pad_Buttons;
with Pad_USB;                 use Pad_USB;
with USB_Port;

package body Pad_Commands is
   use type Keel.USB.Byte, Keel.USB.Word;

   function Arg (Args : Arguments; N : Positive) return String
     renames Keel.CLI.Words.Word;

   function Hex2 (B : Byte) return String is
      H : constant String := "0123456789abcdef";
   begin
      return [H (Natural (B / 16) + 1), H (Natural (B mod 16) + 1)];
   end Hex2;

   function Descriptor_Name (T : Byte) return String is
     (case T is
         when Device_Type        => "device",
         when Configuration_Type => "configuration",
         when String_Type        => "string",
         when Qualifier_Type     => "device qualifier",
         when HID_Type           => "HID",
         when Report_Type        => "HID report",
         when others             => "type " & Hex2 (T));

   function Feature_Name (S : Setup_Packet) return String is
     ((if S.Request = Set_Feature then "SET_FEATURE "
       else "CLEAR_FEATURE ")
      & (if S.Target = To_Endpoint then "halt " & Hex2 (Low (S.Index))
         else "remote wakeup"));

   --  A request as the specifications name it. Class requests are
   --  CDC's on interface 0 and HID's on interface 2.
   function Request_Name (S : Setup_Packet) return String is
      N : constant String := Image (Natural (Low (S.Value)));
   begin
      case S.Kind is
         when Keel.USB.Standard =>
            case S.Request is
               when Get_Descriptor =>
                  return "GET_DESCRIPTOR "
                    & Descriptor_Name (High (S.Value))
                    & (if Low (S.Value) = 0 then "" else " " & N);
               when Set_Address       => return "SET_ADDRESS " & N;
               when Set_Configuration =>
                  return "SET_CONFIGURATION " & N;
               when Get_Configuration => return "GET_CONFIGURATION";
               when Get_Status        => return "GET_STATUS";
               when Get_Interface     => return "GET_INTERFACE";
               when Set_Interface     => return "SET_INTERFACE";
               when Set_Feature | Clear_Feature =>
                  return Feature_Name (S);
               when others => return "request " & Hex2 (S.Request);
            end case;
         when Class =>
            if Low (S.Index) = 2 then
               case S.Request is
                  when Set_Idle     => return "SET_IDLE";
                  when Get_Idle     => return "GET_IDLE";
                  when Set_Report   => return "SET_REPORT";
                  when Get_Report   => return "GET_REPORT";
                  when Set_Protocol => return "SET_PROTOCOL " & N;
                  when Get_Protocol => return "GET_PROTOCOL";
                  when others       => null;
               end case;
            else
               case S.Request is
                  when Set_Line_Coding => return "SET_LINE_CODING";
                  when Get_Line_Coding => return "GET_LINE_CODING";
                  when Set_Control_Line_State =>
                     return "SET_CONTROL_LINE_STATE " & N;
                  when Send_Break => return "SEND_BREAK";
                  when others     => null;
               end case;
            end if;
            return "class " & Hex2 (S.Request);
         when others =>
            return "vendor " & Hex2 (S.Request);
      end case;
   end Request_Name;

   function State_Name return String is
     (if Device_Stack.Suspended then "suspended"
      else (case Device_Stack.State is
               when Default    => "waiting for an address",
               when Addressed  => "addressed",
               when Configured => "configured"));

   function Line_Name (L : Natural) return String is
     (case L is
         when 0      => "SE0",
         when 1      => "J",
         when 2      => "K",
         when others => "SE1");

   function Coding_Image (L : Line_Coding) return String is
      Rate : constant String := L.Rate'Image;
   begin
      return Rate (Rate'First + 1 .. Rate'Last) & " "
        & Image (Natural (L.Bits))
        & (case L.Parity is
              when None => "N", when Odd => "O", when Even => "E",
              when Mark => "M", when Space => "S")
        & (case L.Stop is
              when One => "1", when One_And_A_Half => "1.5",
              when Two => "2");
   end Coding_Image;

   procedure Show_Device is
      S : constant Device_Stack.Counts := Device_Stack.Statistics;
      P : constant Console.Counts := Console.Statistics;
      L : constant LEDs := Keys.Lights;
   begin
      Put_Line (USB_Port.Name);
      Put_Line (State_Name & ", address "
                & Image (Natural (Device_Stack.Address))
                & ", configuration "
                & Image (Natural (Device_Stack.Configuration))
                & ", frame " & Image (USB_Port.Frame)
                & ", line " & Line_Name (USB_Port.Line_State));
      Put_Line ("resets " & Image (S.Resets) & ", setups "
                & Image (S.Setups) & ", stalls " & Image (S.Stalls)
                & ", suspends " & Image (S.Suspends)
                & ", bus errors " & Image (USB_Port.Errors));
      Put_Line ("serial: " & (if Console.Is_Open then "open"
                              else "closed")
                & ", " & Coding_Image (Console.Coding)
                & ", received " & Image (P.Received)
                & ", sent " & Image (P.Sent)
                & ", dropped " & Image (P.Dropped));
      Put_Line ("keyboard: " & (if Keys.Is_Ready then "ready"
                                else "not configured")
                & ", "
                & (if Keys.Protocol = 0 then "boot" else "report")
                & " protocol, " & Image (Keys.Reports_Sent)
                & " reports, LEDs"
                & (if L.Num_Lock then " num" else "")
                & (if L.Caps_Lock then " caps" else "")
                & (if L.Scroll_Lock then " scroll" else "")
                & (if L = (others => False) then " off" else ""));
   end Show_Device;

   --  Oldest first: the eight bytes, the request, and what the data
   --  stage carried
   procedure Show_Requests is
      H    : Device_Stack.History_List;
      Last : Natural;
   begin
      Device_Stack.Recent (H, Last);
      for I in 1 .. Last loop
         declare
            E     : Device_Stack.Record_Entry renames H (I);
            Bytes : String (1 .. 23) := [others => ' '];
         begin
            for B in E.Packet'Range loop
               Bytes (3 * B + 1 .. 3 * B + 2) := Hex2 (E.Packet (B));
            end loop;
            Put_Line ((if I < 10 then " " else "") & Image (I) & "  "
                      & Bytes & "  " & Request_Name (Decode (E.Packet))
                      & ": " & (if E.Stalled then "stall"
                                else Image (E.Bytes) & " bytes"));
         end;
      end loop;
   end Show_Requests;

   --  usb [requests]
   procedure USB (Args : Arguments) is
   begin
      if Count (Args) = 1 then
         Show_Device;
      elsif Count (Args) = 2 and then Arg (Args, 2) = "requests" then
         Show_Requests;
      else
         Show_Usage ("usb");
      end if;
   end USB;

   procedure List is
   begin
      for B in Button loop
         Put_Line (Image (B) & "  " & Pad_Buttons.Pin_Of (B) & "  "
                   & Macros.Image (Get (B)) & "  (pressed "
                   & Image (Presses (B)) & ")");
      end loop;
   end List;

   --  macro [<n> <chord> | <n> type <text> | <n> test]
   procedure Macro (Args : Arguments) is
      N  : Number;
      OK : Boolean;
      M  : Macros.Macro;
   begin
      if Count (Args) = 1 then
         List;
         return;
      end if;
      if Count (Args) >= 3 then
         To_Number (Arg (Args, 2), N, OK);
         OK := OK and then N in Button;
      else
         OK := False;
      end if;
      if not OK then
         Show_Usage ("macro");
         return;
      end if;
      if Count (Args) = 3 and then Arg (Args, 3) = "test" then
         Fire (N, OK);
         Put_Line (if OK then "macro " & Image (N) & ": sent"
                   else "macro " & Image (N)
                        & ": not sent, no host has the keyboard");
      elsif Count (Args) >= 4 and then Arg (Args, 3) = "type" then
         declare
            Line : String (1 .. Max_Spec) := [others => ' '];
            Used : Natural := 0;
         begin
            --  The words after "type", one space between each
            for W in 4 .. Count (Args) loop
               for C of Arg (Args, W) loop
                  exit when Used = Max_Spec;
                  Used := Used + 1;
                  Line (Used) := C;
               end loop;
               if W < Count (Args) and then Used < Max_Spec then
                  Used := Used + 1;
               end if;
            end loop;
            Set (N, Text_Macro (Line (1 .. Used)));
            Put_Line (Image (N) & "  " & Macros.Image (Get (N)));
         end;
      elsif Count (Args) = 3 then
         Parse_Chord (Arg (Args, 3), M, OK);
         if OK then
            Set (N, M);
            Put_Line (Image (N) & "  " & Macros.Image (M));
         else
            Put_Line ("not a chord: " & Arg (Args, 3));
         end if;
      else
         Show_Usage ("macro");
      end if;
   end Macro;

   procedure Register is
      Stat : Status;
   begin
      Console_Shell.Register
        ("usb", "usb [requests]", USB'Access, Stat);
      pragma Assert (Stat = Ok);
      Console_Shell.Register
        ("macro", "macro [<n> <chord>|<n> type <text>|<n> test]",
         Macro'Access, Stat);
      pragma Assert (Stat = Ok);
   end Register;
end Pad_Commands;
