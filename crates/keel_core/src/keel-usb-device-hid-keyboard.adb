--  SPDX-License-Identifier: Apache-2.0
with Keel.Ring_Buffers;

package body Keel.USB.Device.HID.Keyboard is
   package Queues is new Keel.Ring_Buffers
     (Key_Report, Released, Queue_Bits);
   use Queues;

   Queue  : Ring;
   Active : Boolean := False;
   Busy   : Boolean := False;
   --  The report the host has now, for GET_REPORT
   Shown  : Key_Report;
   LED    : LEDs;
   Idle   : Byte := 0;
   Proto  : Byte := 1;
   Count  : Natural := 0;

   --  The HID descriptor (HID 1.11, 6.2.1), as the configuration has
   --  it: version 1.11, no country, one report descriptor
   function HID_Descriptor return Byte_Array is
     ([9, HID_Type, 16#11#, 16#01#, 0, 1, Report_Type,
       Byte (Keyboard_Report'Length), 0]);

   procedure Setup
     (C      : in out Port.Controller;
      S      : Setup_Packet;
      Act    : out Class_Action;
      Reply  : out Reply_Bytes;
      Length : out Natural)
   is
      pragma Unreferenced (C);
   begin
      Act := Decide (S);
      Reply := [others => 0];
      Length := 0;
      case Act is
         when Send_Data =>
            if S.Kind = Standard and then High (S.Value) = Report_Type
            then
               Length := Keyboard_Report'Length;
               Reply (0 .. Length - 1) := Keyboard_Report;
            elsif S.Kind = Standard then
               Length := 9;
               Reply (0 .. 8) := HID_Descriptor;
            elsif S.Request = Get_Report then
               Length := 8;
               Reply (0 .. 7) := Encode (Shown);
            else
               Length := 1;
               Reply (0) :=
                 (if S.Request = Get_Idle then Idle else Proto);
            end if;
         when Status_Only =>
            if S.Request = Set_Idle then
               Idle := High (S.Value);
            else
               Proto := Low (S.Value);
            end if;
         when others =>
            null;
      end case;
   end Setup;

   procedure Data
     (C : in out Port.Controller; S : Setup_Packet; D : Byte_Array)
   is
      pragma Unreferenced (C);
   begin
      --  SET_REPORT, output: the LED byte
      if S.Request = Set_Report and then D'Length >= 1 then
         LED := LEDs_Of (D (D'First));
      end if;
   end Data;

   procedure Configured (C : in out Port.Controller; On : Boolean) is
      pragma Unreferenced (C);
   begin
      Active := On;
      Busy := False;
      Shown := Released;
   end Configured;

   procedure Endpoint_Event (C : in out Port.Controller; E : Event) is
      pragma Unreferenced (C);
   begin
      if E.Kind = Sent and then E.In_Number = Report_In then
         Busy := False;
      end if;
   end Endpoint_Event;

   procedure Poll (C : in out Port.Controller) is
   begin
      if Active and then not Busy and then not Is_Empty (Queue) then
         Pop (Queue, Shown);
         Port.Send (C, Report_In, Encode (Shown));
         Busy := True;
         if Count < Natural'Last then
            Count := Count + 1;
         end if;
      end if;
   end Poll;

   procedure Press
     (Mods : Modifiers; Key : Usage; Queued : out Boolean) is
   begin
      Queued := Capacity - Length (Queue) >= 2;
      if Queued then
         Push (Queue, (Mods => Mods, Keys => [Key, 0, 0, 0, 0, 0]));
         Push (Queue, Released);
      end if;
   end Press;

   procedure Type_Text (Text : String; Count : out Natural) is
      Key    : Usage;
      Shift  : Boolean;
      Found  : Boolean;
      Queued : Boolean;
   begin
      Count := 0;
      for Ch of Text loop
         Key_For (Ch, Key, Shift, Found);
         if Found then
            Press
              ([Left_Shift => Shift, others => False], Key, Queued);
            exit when not Queued;
         end if;
         Count := Count + 1;
      end loop;
   end Type_Text;

   function Waiting return Natural is (Length (Queue));
   function Is_Ready return Boolean is (Active);
   function Lights return LEDs is (LED);
   function Idle_Rate return Byte is (Idle);
   function Protocol return Byte is (Proto);
   function Reports_Sent return Natural is (Count);
end Keel.USB.Device.HID.Keyboard;
