--  SPDX-License-Identifier: Apache-2.0
package body Pad_USB is
   use type Byte, Word;
   UDC : USB_Port.Controller;

   --  Interfaces 0 and 1 are the serial port, 2 the keyboard. The
   --  port's requests go to its communications interface, 0.
   Console_Interface  : constant := 0;
   Keyboard_Interface : constant := 2;

   procedure Start (Stat : out Status) is
   begin
      USB_Port.Open (Stat);
      if Stat = Ok then
         Device_Stack.Start (UDC, Stat);
      end if;
   end Start;

   procedure Poll is
   begin
      Device_Stack.Poll (UDC);
      Console.Poll (UDC);
      Keys.Poll (UDC);
   end Poll;

   function For_Keyboard (S : Setup_Packet) return Boolean is
     (S.Target = To_Interface and then S.Index = Keyboard_Interface);
   function For_Console (S : Setup_Packet) return Boolean is
     (S.Target = To_Interface and then S.Index = Console_Interface);

   procedure Class_Setup
     (C      : in out USB_Port.Controller;
      S      : Setup_Packet;
      Act    : out Class_Action;
      Reply  : out Reply_Bytes;
      Length : out Natural) is
   begin
      if For_Keyboard (S) then
         Keys.Setup (C, S, Act, Reply, Length);
      elsif For_Console (S) then
         Console.Setup (C, S, Act, Reply, Length);
      else
         Act := Refuse;
         Reply := [others => 0];
         Length := 0;
      end if;
   end Class_Setup;

   procedure Class_Data
     (C : in out USB_Port.Controller; S : Setup_Packet;
      Data : Byte_Array) is
   begin
      if For_Keyboard (S) then
         Keys.Data (C, S, Data);
      elsif For_Console (S) then
         Console.Data (C, S, Data);
      end if;
   end Class_Data;

   procedure Configured (C : in out USB_Port.Controller; Value : Byte)
   is
   begin
      Console.Configured (C, Value /= 0);
      Keys.Configured (C, Value /= 0);
   end Configured;

   procedure Endpoint_Event (C : in out USB_Port.Controller; E : Event)
   is
      N : constant Endpoint_Number :=
        (if E.Kind = Sent then E.In_Number
         elsif E.Kind = Received then E.Out_Number else 0);
   begin
      if N = Keys_In.Number then
         Keys.Endpoint_Event (C, E);
      elsif N = Console_In.Number then
         Console.Endpoint_Event (C, E);
      end if;
   end Endpoint_Event;
end Pad_USB;
