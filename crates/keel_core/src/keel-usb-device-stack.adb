--  SPDX-License-Identifier: Apache-2.0
package body Keel.USB.Device.Stack is
   package D renames Keel.USB.Descriptors;
   use type D.Item_Kind;

   --  Endpoint 0 between packets of a control transfer (8.5.3)
   type Stage is (Idle, Data_In, Data_Out, Status_In, Status_Out);

   K       : Knowledge;
   Now     : Stage := Idle;
   Request : Setup_Packet;
   --  Applied when the status stage is done
   Pending : Decision;

   --  A data stage: Total bytes of Buffer to send, Gone of them, or
   --  Got of an expected Request.Length arrived
   Buffer    : Byte_Array (0 .. 9 * D.Item_Index'Last - 1);
   Total     : Natural := 0;
   Gone      : Natural := 0;
   Got       : Natural := 0;
   Last_Sent : Boolean := False;

   Given    : Device_Address := 0;
   Sleeping : Boolean := False;
   Stats    : Counts;
   History  : History_List;
   Filled   : Natural := 0;

   procedure Bump (N : in out Natural) is
   begin
      if N < Natural'Last then
         N := N + 1;
      end if;
   end Bump;

   --  What a bus reset leaves: the default state, address 0
   function Fresh return Knowledge is
      F : Knowledge;
   begin
      F.Config_Value := Config (Config'First).Value;
      F.Self_Powered := Config (Config'First).Self_Powered;
      F.Interfaces :=
        Byte (D.Interfaces_In (Config, Config'Last));
      return F;
   end Fresh;

   procedure Note (Stalled : Boolean; Bytes : Natural) is
      E : constant Record_Entry :=
        (Packet => Encode (Request), Stalled => Stalled,
         Bytes => Bytes);
   begin
      if Filled = History_Size then
         History (1 .. History_Size - 1) := History (2 .. History_Size);
         History (History_Size) := E;
      else
         Filled := Filled + 1;
         History (Filled) := E;
      end if;
   end Note;

   procedure Refuse (C : in out Port.Controller) is
   begin
      --  Both directions: the host may be in the data stage or the
      --  status stage when it sees the STALL
      Port.Stall (C, (0, Data_In), True);
      Port.Stall (C, (0, Data_Out), True);
      Now := Idle;
      Bump (Stats.Stalls);
      Note (Stalled => True, Bytes => 0);
   end Refuse;

   --  The status stage of a request with no data, or with data from
   --  the host: an empty packet to the host
   procedure Send_Status (C : in out Port.Controller) is
   begin
      Port.Send (C, 0, Buffer (1 .. 0));
      Now := Status_In;
   end Send_Status;

   procedure Send_Next (C : in out Port.Controller) is
      Ch : constant Chunk := Next (Total, Gone, Request.Length);
   begin
      Port.Send (C, 0, Buffer (Gone .. Gone + Ch.Length - 1));
      Gone := Gone + Ch.Length;
      Last_Sent := Ch.Last;
   end Send_Next;

   --  A data stage to the host from Buffer (0 .. Available - 1).
   --  Endpoint 0 is armed for the status packet from the start, so
   --  a host that ends the stage early is heard.
   procedure Send_Data (C : in out Port.Controller; Available : Natural)
   is
   begin
      Total := Answer_Length (Available, Request.Length);
      Gone := 0;
      Now := Data_In;
      Port.Arm (C, 0);
      Send_Next (C);
      Note (Stalled => False, Bytes => Total);
   end Send_Data;

   --  SET_CONFIGURATION's work: open the configuration's endpoints,
   --  or forget them, and tell the classes
   procedure Use_Configuration (C : in out Port.Controller; V : Byte) is
   begin
      if K.Config /= 0 then
         K.Opened := [others => [others => False]];
         K.Halted := [others => [others => False]];
         K.Config := 0;
         K.State := Addressed;
         Configured (C, 0);
      end if;
      if V /= 0 then
         for I of Config loop
            if I.Kind = D.Endpoint_Item then
               Port.Open (C, I.Address, I.Transfer, I.Size);
               K.Opened (I.Address.Number, I.Address.Dir) := True;
            end if;
         end loop;
         K.Config := V;
         K.State := Configured;
         Configured (C, V);
      end if;
   end Use_Configuration;

   --  After the status stage: what the request changes
   procedure Apply (C : in out Port.Controller) is
   begin
      case Pending.Change is
         when Nothing =>
            null;
         when New_Address =>
            Port.Set_Address (C, Pending.Address);
            Given := Pending.Address;
            K.State :=
              (if Pending.Address = 0 then Default else Addressed);
         when New_Configuration =>
            Use_Configuration (C, Pending.Config);
         when Halt | Unhalt =>
            Port.Stall (C, Pending.Target, Pending.Change = Halt);
            K.Halted (Pending.Target.Number, Pending.Target.Dir) :=
              Pending.Change = Halt;
      end case;
      Pending := (others => <>);
   end Apply;

   procedure To_The_Class (C : in out Port.Controller) is
      Act    : Class_Action;
      Reply  : Reply_Bytes;
      Length : Natural;
   begin
      Class_Setup (C, Request, Act, Reply, Length);
      case Act is
         when Refuse =>
            Refuse (C);
         when Status_Only =>
            Note (Stalled => False, Bytes => 0);
            Send_Status (C);
         when Expect_Data =>
            Got := 0;
            Now := Data_Out;
            Port.Arm (C, 0);
         when Send_Data =>
            Length := Natural'Min (Length, Reply'Length);
            Buffer (0 .. Length - 1) := Reply (0 .. Length - 1);
            Send_Data (C, Length);
      end case;
   end To_The_Class;

   procedure Setup (C : in out Port.Controller; S : Setup_Packet) is
      Last  : Natural;
      Found : Boolean;
   begin
      Request := S;
      Pending := Decide (S, K);
      Bump (Stats.Setups);
      case Pending.Act is
         when Stall =>
            Refuse (C);
         when No_Data =>
            Note (Stalled => False, Bytes => 0);
            Send_Status (C);
         when Send_Device =>
            Buffer (0 .. 17) := D.Encode (Device);
            Send_Data (C, 18);
         when Send_Configuration =>
            D.Encode (Config, Buffer, Last);
            Send_Data (C, Last + 1);
         when Send_String =>
            D.Encode_String
              (Strings, Pending.Value, Buffer, Last, Found);
            if Found then
               Send_Data (C, Last + 1);
            else
               Refuse (C);
            end if;
         when Send_Status =>
            Buffer (0 .. 1) :=
              [Low (Pending.Status), High (Pending.Status)];
            Send_Data (C, 2);
         when Send_Byte =>
            Buffer (0) := Pending.Value;
            Send_Data (C, 1);
         when To_Class =>
            To_The_Class (C);
      end case;
   end Setup;

   --  Endpoint 0 IN: a packet of the data stage went, or the status
   procedure In_Done (C : in out Port.Controller) is
   begin
      case Now is
         when Data_In =>
            if Last_Sent then
               Now := Status_Out;
            else
               Send_Next (C);
            end if;
         when Status_In =>
            Now := Idle;
            Apply (C);
         when others =>
            null;
      end case;
   end In_Done;

   --  Endpoint 0 OUT: data for a class, or the status of a read
   procedure Out_Done
     (C : in out Port.Controller; Count : Packet_Length)
   is
      Packet : Byte_Array (0 .. Max_Packet - 1);
      N      : Packet_Length;
   begin
      Port.Take (C, 0, Packet, N);
      case Now is
         when Data_Out =>
            N := Natural'Min (N, Natural (Request.Length) - Got);
            Buffer (Got .. Got + N - 1) := Packet (0 .. N - 1);
            Got := Got + N;
            if Got = Natural (Request.Length) or else Count < Max_Packet
            then
               Class_Data (C, Request, Buffer (0 .. Got - 1));
               Note (Stalled => False, Bytes => Got);
               Send_Status (C);
            else
               Port.Arm (C, 0);
            end if;
         when Data_In | Status_Out =>
            --  The host's status packet, or its early end of the stage
            Now := Idle;
         when others =>
            null;
      end case;
   end Out_Done;

   procedure Start (C : in out Port.Controller; Stat : out Status) is
   begin
      if not D.Well_Formed (Config) or else Strings'First /= 1
        or else Strings'Last > 4096
      then
         Stat := Not_Supported;
         return;
      end if;
      K := Fresh;
      Now := Idle;
      Port.Connect (C, True);
      Stat := Ok;
   end Start;

   procedure Poll (C : in out Port.Controller) is
      E : Event;
   begin
      for Try in 1 .. 16 loop
         Port.Poll (C, E);
         case E.Kind is
            when None =>
               exit;
            when Bus_Reset =>
               if K.Config /= 0 then
                  Configured (C, 0);
               end if;
               K := Fresh;
               Now := Idle;
               Given := 0;
               Sleeping := False;
               Bump (Stats.Resets);
            when Setup =>
               Setup (C, Decode (E.Packet));
            when Sent =>
               if E.In_Number = 0 then
                  In_Done (C);
               else
                  Endpoint_Event (C, E);
               end if;
            when Received =>
               if E.Out_Number = 0 then
                  Out_Done (C, E.Count);
               else
                  Endpoint_Event (C, E);
               end if;
            when Suspend =>
               Sleeping := True;
               Bump (Stats.Suspends);
            when Resume =>
               Sleeping := False;
         end case;
      end loop;
   end Poll;

   function State return Device_State is (K.State);
   function Configuration return Byte is (K.Config);
   function Address return Device_Address is (Given);
   function Suspended return Boolean is (Sleeping);
   function Statistics return Counts is (Stats);

   procedure Recent (H : out History_List; Last : out Natural) is
   begin
      H := History;
      Last := Filled;
   end Recent;
end Keel.USB.Device.Stack;
