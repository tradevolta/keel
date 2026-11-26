--  SPDX-License-Identifier: Apache-2.0
with Keel.Ring_Buffers;

package body Keel.USB.Device.CDC_ACM.Serial is
   package Rings is new Keel.Ring_Buffers (Byte, 0, Ring_Bits);
   use Rings;

   To_Host   : Ring;
   From_Host : Ring;

   Current  : Line_Coding;
   Line     : Line_State;
   Active   : Boolean := False;
   --  A packet queued on Data_In and not yet taken by the host
   Busy     : Boolean := False;
   --  The last packet was full: a short one must end the transfer
   Must_End : Boolean := False;
   --  Data_Out is armed for the host's next packet
   Armed    : Boolean := False;
   Stats    : Counts;

   procedure Add (N : in out Natural; By : Natural) is
   begin
      N := (if N > Natural'Last - By then Natural'Last else N + By);
   end Add;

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
      if Act = Send_Data then
         --  GET_LINE_CODING: the seven bytes the host last set
         Reply (0 .. 6) := Encode (Current);
         Length := 7;
      elsif Act = Status_Only
        and then S.Request = Set_Control_Line_State
      then
         Line := State_Of (S.Value);
      end if;
   end Setup;

   procedure Data
     (C : in out Port.Controller; S : Setup_Packet; D : Byte_Array)
   is
      pragma Unreferenced (C);
      New_Coding : Line_Coding;
      Valid      : Boolean;
   begin
      if S.Request = Set_Line_Coding and then D'Length = 7 then
         Decode (D, New_Coding, Valid);
         if Valid then
            Current := New_Coding;
         end if;
      end if;
   end Data;

   procedure Configured (C : in out Port.Controller; On : Boolean) is
   begin
      Active := On;
      Busy := False;
      Must_End := False;
      Armed := False;
      Line := (others => <>);
      if On then
         Port.Arm (C, Data_Out);
         Armed := True;
      end if;
   end Configured;

   --  Take the host's packet into the ring. The endpoint stays
   --  unarmed until there is room for a whole packet: until then
   --  the controller answers NAK, and the host waits.
   procedure Endpoint_Event (C : in out Port.Controller; E : Event) is
      Packet : Byte_Array (0 .. Max_Packet - 1);
      N      : Packet_Length;
   begin
      case E.Kind is
         when Received =>
            if E.Out_Number = Data_Out then
               Port.Take (C, Data_Out, Packet, N);
               Armed := False;
               for I in 0 .. N - 1 loop
                  if Is_Full (From_Host) then
                     Add (Stats.Dropped, 1);
                  else
                     Push (From_Host, Packet (I));
                     Add (Stats.Received, 1);
                  end if;
               end loop;
            end if;
         when Sent =>
            if E.In_Number = Data_In then
               Busy := False;
            end if;
         when others =>
            null;
      end case;
   end Endpoint_Event;

   procedure Poll (C : in out Port.Controller) is
      Packet : Byte_Array (0 .. Max_Packet - 1);
      N      : Natural := 0;
   begin
      if not Active then
         return;
      end if;
      if not Armed and then Capacity - Length (From_Host) >= Max_Packet
      then
         Port.Arm (C, Data_Out);
         Armed := True;
      end if;
      if Busy then
         return;
      end if;
      while N < Max_Packet and then not Is_Empty (To_Host) loop
         Pop (To_Host, Packet (N));
         N := N + 1;
      end loop;
      if N > 0 or else Must_End then
         Port.Send (C, Data_In, Packet (0 .. N - 1));
         Busy := True;
         Must_End := N = Max_Packet;
         Add (Stats.Sent, N);
         Add (Stats.Packets, 1);
      end if;
   end Poll;

   --  Waits in a row without room before Write gives up on a
   --  terminal that has stopped reading
   Patience : constant := 200_000;

   procedure Write (Text : String) is
      Waits : Natural := 0;
   begin
      for Ch of Text loop
         while Is_Full (To_Host) and then Is_Open
           and then Waits < Patience
         loop
            Wait;
            Waits := Waits + 1;
         end loop;
         if Is_Full (To_Host) then
            Add (Stats.Dropped, 1);
         else
            Push (To_Host, Character'Pos (Ch));
            Waits := 0;
         end if;
      end loop;
   end Write;

   procedure Read (Ch : out Character; Got : out Boolean) is
      B : Byte;
   begin
      Got := not Is_Empty (From_Host);
      Ch := ASCII.NUL;
      if Got then
         Pop (From_Host, B);
         Ch := Character'Val (B);
      end if;
   end Read;

   function Space return Natural is (Capacity - Length (To_Host));
   function Coding return Line_Coding is (Current);
   function Lines return Line_State is (Line);
   function Is_Open return Boolean is (Active and then Line.DTR);
   function Statistics return Counts is (Stats);
end Keel.USB.Device.CDC_ACM.Serial;
