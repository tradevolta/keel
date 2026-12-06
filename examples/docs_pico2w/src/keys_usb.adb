--  SPDX-License-Identifier: Apache-2.0
package body Keys_USB is

   procedure Poll is
   begin
      Device_Stack.Poll (Chip);
      Keys.Poll (Chip);
   end Poll;

   procedure Class_Setup
     (C      : in out UDC.Controller;
      S      : Setup_Packet;
      Act    : out Class_Action;
      Reply  : out Reply_Bytes;
      Length : out Natural) is
   begin
      Keys.Setup (C, S, Act, Reply, Length);
   end Class_Setup;

   procedure Class_Data
     (C : in out UDC.Controller; S : Setup_Packet; Data : Byte_Array) is
   begin
      Keys.Data (C, S, Data);
   end Class_Data;

   procedure Configured (C : in out UDC.Controller; Value : Byte) is
      use type Byte;
   begin
      Keys.Configured (C, Value /= 0);
   end Configured;

   procedure Endpoint_Event (C : in out UDC.Controller; E : Event) is
   begin
      Keys.Endpoint_Event (C, E);
   end Endpoint_Event;

   procedure Start (Stat : out Status) is
   begin
      UDC.Open (Chip, Stat);
      if Stat = Ok then
         Device_Stack.Start (Chip, Stat);
      end if;
   end Start;
end Keys_USB;
