--  SPDX-License-Identifier: Apache-2.0
package body USB_Model is
   use type Word;
   procedure Push (C : in out Controller; E : Event) is
   begin
      C.Queued := C.Queued + 1;
      C.Queue (C.Queued) := E;
   end Push;

   procedure Poll (C : in out Controller; E : out Event) is
   begin
      if C.Queued = 0 then
         E := (Kind => None);
      else
         E := C.Queue (1);
         C.Queue (1 .. C.Queued - 1) := C.Queue (2 .. C.Queued);
         C.Queued := C.Queued - 1;
      end if;
   end Poll;

   procedure Open
     (C : in out Controller; E : Endpoint; Kind : Transfer_Type;
      Size : Packet_Length)
   is
      pragma Unreferenced (Kind, Size);
   begin
      C.Opened (E.Number, E.Dir) := True;
      C.Stalled (E.Number, E.Dir) := False;
   end Open;

   procedure Send
     (C : in out Controller; N : Endpoint_Number; Data : Byte_Array) is
   begin
      if C.In_Packet (N).Full or else Data'Length > 64 then
         raise Program_Error with "IN packet on a busy endpoint";
      end if;
      C.In_Packet (N).Bytes (0 .. Data'Length - 1) := Data;
      C.In_Packet (N).Count := Data'Length;
      C.In_Packet (N).Full := True;
   end Send;

   procedure Arm (C : in out Controller; N : Endpoint_Number) is
   begin
      C.Armed (N, Data_Out) := True;
   end Arm;

   procedure Take
     (C : in out Controller; N : Endpoint_Number;
      Data : out Byte_Array; Count : out Packet_Length) is
   begin
      Data := [others => 0];
      Count := C.Out_Packet (N).Count;
      Data (Data'First .. Data'First + Count - 1) :=
        C.Out_Packet (N).Bytes (0 .. Count - 1);
   end Take;

   procedure Stall
     (C : in out Controller; E : Endpoint; On : Boolean) is
   begin
      C.Stalled (E.Number, E.Dir) := On;
   end Stall;

   procedure Set_Address (C : in out Controller; A : Device_Address) is
   begin
      C.Address := A;
   end Set_Address;

   procedure Connect (C : in out Controller; On : Boolean) is
   begin
      C.Up := On;
   end Connect;

   procedure Bus_Reset (C : in out Controller) is
   begin
      C.In_Packet := [others => (others => <>)];
      C.Armed := [others => [others => False]];
      C.Opened := [others => [others => False]];
      C.Stalled := [others => [others => False]];
      C.Address := 0;
      Push (C, (Kind => Keel.USB.Bus_Reset));
   end Bus_Reset;

   --  Run the device until Ready, as a host keeps polling with
   --  tokens the device NAKs
   generic
      with function Ready return Boolean;
   function Pump_Until (Pump : Pump_Procedure) return Boolean;

   function Pump_Until (Pump : Pump_Procedure) return Boolean is
   begin
      for Try in 1 .. 200 loop
         if Ready then
            return True;
         end if;
         Pump.all;
      end loop;
      return Ready;
   end Pump_Until;

   procedure Control
     (C      : in out Controller;
      Pump   : Pump_Procedure;
      S      : Setup_Packet;
      Data   : Byte_Array;
      Back   : out Byte_Array;
      Last   : out Integer;
      Answer : out Result)
   is
      function In_Ready return Boolean is
        (C.In_Packet (0).Full or else C.Stalled (0, Data_In));
      function Out_Ready return Boolean is
        (C.Armed (0, Data_Out) or else C.Stalled (0, Data_Out));
      function Wait_In is new Pump_Until (In_Ready);
      function Wait_Out is new Pump_Until (Out_Ready);
      Rec  : Transfer_Record :=
        (Setup => Encode (S), Data => [others => 0], Length => 0,
         Answer => Ack, Address => C.Address);
      Got  : Natural := 0;
      Gone : Natural := 0;
   begin
      Back := [others => 0];
      Last := Back'First - 1;
      Answer := Ack;
      C.Last_Count := 0;
      --  A setup packet clears endpoint 0's halt (8.5.3.4)
      C.Stalled (0, Data_In) := False;
      C.Stalled (0, Data_Out) := False;
      C.In_Packet (0).Full := False;
      C.Armed (0, Data_Out) := False;
      Push (C, (Kind => Setup, Packet => Encode (S)));
      if S.To_Host and then S.Length > 0 then
         loop
            if not Wait_In (Pump) then
               Answer := No_Answer;
               exit;
            elsif C.Stalled (0, Data_In) then
               Answer := Stalled;
               exit;
            end if;
            declare
               P : Packet renames C.In_Packet (0);
            begin
               for I in 0 .. P.Count - 1 loop
                  if Back'First + Got <= Back'Last then
                     Back (Back'First + Got) := P.Bytes (I);
                  end if;
                  Rec.Data (Got) := P.Bytes (I);
                  Got := Got + 1;
               end loop;
               P.Full := False;
               C.Last_Count := C.Last_Count + 1;
               Push (C, (Kind => Sent, In_Number => 0));
               exit when P.Count < 64 or else Got >= Natural (S.Length);
            end;
         end loop;
         if Answer = Ack then
            --  The status stage: an empty packet to the device
            if not Wait_Out (Pump) then
               Answer := No_Answer;
            elsif C.Stalled (0, Data_Out) then
               Answer := Stalled;
            else
               C.Out_Packet (0).Count := 0;
               C.Armed (0, Data_Out) := False;
               Push
                 (C, (Kind => Received, Out_Number => 0, Count => 0));
               Pump.all;
            end if;
         end if;
         Last := Back'First + Natural'Min (Got, Back'Length) - 1;
         Rec.Length := Got;
      else
         while Gone < Natural (S.Length) loop
            if not Wait_Out (Pump) then
               Answer := No_Answer;
               exit;
            elsif C.Stalled (0, Data_Out) then
               Answer := Stalled;
               exit;
            end if;
            declare
               N : constant Natural :=
                 Natural'Min (64, Natural (S.Length) - Gone);
            begin
               C.Out_Packet (0).Bytes (0 .. N - 1) :=
                 Data (Data'First + Gone .. Data'First + Gone + N - 1);
               C.Out_Packet (0).Count := N;
               Rec.Data (Gone .. Gone + N - 1) :=
                 Data (Data'First + Gone .. Data'First + Gone + N - 1);
               C.Armed (0, Data_Out) := False;
               Gone := Gone + N;
               C.Last_Count := C.Last_Count + 1;
               Push
                 (C, (Kind => Received, Out_Number => 0, Count => N));
            end;
         end loop;
         Rec.Length := Gone;
         if Answer = Ack then
            --  The status stage: an empty packet from the device
            if not Wait_In (Pump) then
               Answer := No_Answer;
            elsif C.Stalled (0, Data_In) then
               Answer := Stalled;
            elsif C.In_Packet (0).Count /= 0 then
               raise Program_Error with "status stage with data";
            else
               C.In_Packet (0).Full := False;
               Push (C, (Kind => Sent, In_Number => 0));
               Pump.all;
            end if;
         end if;
      end if;
      Rec.Answer := Answer;
      if C.Logged < C.Log'Last then
         C.Logged := C.Logged + 1;
         C.Log (C.Logged) := Rec;
      end if;
   end Control;

   procedure Read_Packet
     (C : in out Controller; N : Endpoint_Number;
      Data : out Byte_Array; Last : out Integer; Got : out Boolean)
   is
      P : Packet renames C.In_Packet (N);
   begin
      Data := [others => 0];
      Last := Data'First - 1;
      Got := P.Full and then C.Opened (N, Data_In)
             and then not C.Stalled (N, Data_In);
      if Got then
         Data (Data'First .. Data'First + P.Count - 1) :=
           P.Bytes (0 .. P.Count - 1);
         Last := Data'First + P.Count - 1;
         P.Full := False;
         Push (C, (Kind => Sent, In_Number => N));
      end if;
   end Read_Packet;

   procedure Write_Packet
     (C : in out Controller; N : Endpoint_Number; Data : Byte_Array;
      Accepted : out Boolean) is
   begin
      Accepted := C.Armed (N, Data_Out) and then C.Opened (N, Data_Out)
                  and then not C.Stalled (N, Data_Out);
      if Accepted then
         C.Out_Packet (N).Bytes (0 .. Data'Length - 1) := Data;
         C.Out_Packet (N).Count := Data'Length;
         C.Armed (N, Data_Out) := False;
         Push (C, (Kind => Received, Out_Number => N,
                   Count => Data'Length));
      end if;
   end Write_Packet;

   function Connected (C : Controller) return Boolean is (C.Up);
   function Address_Of (C : Controller) return Device_Address is
     (C.Address);
   function Is_Open (C : Controller; E : Endpoint) return Boolean is
     (C.Opened (E.Number, E.Dir));
   function Is_Stalled (C : Controller; E : Endpoint) return Boolean is
     (C.Stalled (E.Number, E.Dir));
   function Packets_Of_Last_Transfer (C : Controller) return Natural is
     (C.Last_Count);

   procedure Transfers
     (C : Controller; Log : out Transfer_Log; Last : out Natural) is
   begin
      Log := C.Log;
      Last := C.Logged;
   end Transfers;
end USB_Model;
