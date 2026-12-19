--  SPDX-License-Identifier: Apache-2.0
with Keel.AT_Replies;
with Keel.Time;
with Keel.Telephony.AT_Syntax;
use Keel.Time;
use Keel.Telephony;
use Keel.Telephony.AT_Syntax;
use type Keel.Time.Time_Span;
use type Keel.AT_Replies.Kind;
package body Keel.Device.Modem
  with SPARK_Mode => Off
is
   pragma Warnings (Off, Write);
   pragma Warnings (Off, Read);
   pragma Warnings (Off, Is_Open);

   CR : constant Character := Character'Val (13);
   LF : constant Character := Character'Val (10);

   procedure Add (Counter : in out Natural; Amount : Natural := 1) is
   begin
      if Counter <= Natural'Last - Amount then
         Counter := Counter + Amount;
      else
         Counter := Natural'Last;
      end if;
   end Add;

   procedure Copy_Text
     (Source : String; Target : out String; Last : out Natural)
   is
      Count : Natural := 0;
   begin
      for C of Source loop
         Count := Count + 1;
         Target (Target'First + Count - 1) := C;
      end loop;
      Last := Count;
   end Copy_Text;

   procedure Reset (M : out Handle) is
   begin
      M.Queue_Head := 1;
      M.Queue_Count := 0;
      M.Active := False;
      M.Started := 0;
      M.Current.Last := 0;
      M.Current.Tag_Last := 0;
      M.Current.Purpose := User;
      M.Current.Timeout_Ms := Default_Timeout_Ms;
      M.Completed := (others => <>);
      M.Completed_Ready := False;
      M.Info_Last := 0;
      M.Info_Overflow := False;
      M.Discard_Final := False;
      M.URC_Head := 1;
      M.URC_Count := 0;
      Reader.Reset (M.Lines);
      M.Tx_Next := 1;
      M.Tx_Last := 0;
      M.Reading := Keel.Telephony.No_Reading;
      M.Stats := (others => <>);
   end Reset;

   function Next_Queue_Index (I : Queue_Index) return Queue_Index is
     (if I = Max_Pending then 1 else I + 1);
   function Next_URC_Index (I : URC_Index) return URC_Index is
     (if I = Max_URCs then 1 else I + 1);

   procedure Make_Slot
     (Command : String; Purpose : Command_Purpose; Timeout_Ms : Positive;
      Slot : out Command_Slot; Found : out Boolean)
   is
   begin
      Copy_Text (Command, Slot.Text, Slot.Last);
      Slot.Purpose := Purpose;
      Slot.Timeout_Ms := Timeout_Ms;
      Keel.Telephony.AT_Syntax.Tag_Of
        (Slot.Text (1 .. Slot.Last), Slot.Tag, Slot.Tag_Last, Found);
   end Make_Slot;

   procedure Enqueue
     (M : in out Handle; Slot : Command_Slot; Success : out Boolean)
   is
      Index : Queue_Index;
   begin
      Success := M.Queue_Count < Max_Pending;
      if Success then
         Index := (M.Queue_Head - 1 + M.Queue_Count) mod Max_Pending + 1;
         M.Queue (Index) := Slot;
         M.Queue_Count := M.Queue_Count + 1;
      end if;
   end Enqueue;

   procedure Pop (M : in out Handle; Slot : out Command_Slot) is
   begin
      Slot := M.Queue (M.Queue_Head);
      M.Queue_Head := Next_Queue_Index (M.Queue_Head);
      M.Queue_Count := M.Queue_Count - 1;
   end Pop;

   procedure Append_Info (M : in out Handle; Line : String) is
      Need : Natural := Line'Length;
   begin
      if M.Info_Overflow then
         return;
      end if;
      if M.Info_Last > 0 then
         Need := Need + 1;
      end if;
      if Need > Max_Info - M.Info_Last then
         M.Info_Overflow := True;
         return;
      end if;
      if M.Info_Last > 0 then
         M.Info_Last := M.Info_Last + 1;
         M.Info (M.Info_Last) := LF;
      end if;
      for C of Line loop
         M.Info_Last := M.Info_Last + 1;
         M.Info (M.Info_Last) := C;
      end loop;
   end Append_Info;

   procedure Append_URC
     (M : in out Handle; Line : String; Overflow : Boolean)
   is
      Index : URC_Index;
      Slot : URC_Slot;
   begin
      if M.URC_Count = Max_URCs or else Line'Length > Max_Line then
         Add (M.Stats.URC_Dropped);
         Add (M.Stats.Dropped);
         return;
      end if;
      Index := (M.URC_Head - 1 + M.URC_Count) mod Max_URCs + 1;
      Slot.Overflow := Overflow;
      Slot.Last := 0;
      if not Overflow then
         Copy_Text (Line, Slot.Text, Slot.Last);
      end if;
      M.URCS (Index) := Slot;
      M.URC_Count := M.URC_Count + 1;
   end Append_URC;

   procedure Take_URC
     (M : in out Handle; Slot : out URC_Slot)
   is
   begin
      Slot := M.URCS (M.URC_Head);
      M.URC_Head := Next_URC_Index (M.URC_Head);
      M.URC_Count := M.URC_Count - 1;
   end Take_URC;

   procedure Refresh_State (M : in out Handle) is
   begin
      if M.Reading.State in Closed | Failed then
         return;
      end if;
      if M.Reading.SIM = Keel.Telephony.Ready then
         if Keel.Telephony.Is_Registered (M.Reading.Packet) then
            M.Reading.State := Registered;
         else
            M.Reading.State := SIM_Ready;
         end if;
      else
         M.Reading.State := Probing;
      end if;
   end Refresh_State;

   procedure Handle_URC_State (M : in out Handle; Line : String) is
      Kind : constant Keel.Telephony.AT_Syntax.URC_Kind :=
        Keel.Telephony.AT_Syntax.URC_Kind_Of (Line);
      SIM : Keel.Telephony.SIM_State;
      Network : Keel.Telephony.Network_State;
      Signal : Keel.Telephony.Signal_Quality;
      Found : Boolean;
   begin
      case Kind is
         when Keel.Telephony.AT_Syntax.SIM_Status =>
            Keel.Telephony.Parse_SIM_Line (Line, SIM, Found);
            if Found then
               M.Reading.SIM := SIM;
               Refresh_State (M);
            end if;
         when Keel.Telephony.AT_Syntax.Circuit_Registration =>
            Keel.Telephony.Parse_Registration_Line
              (Line, "+CREG", Network, Found);
            if Found then
               M.Reading.Circuit := Network;
            end if;
         when Keel.Telephony.AT_Syntax.Packet_Registration =>
            if Keel.Telephony.Starts_With (Line, "+CEREG:") then
               Keel.Telephony.Parse_Registration_Line
                 (Line, "+CEREG", Network, Found);
            else
               Keel.Telephony.Parse_Registration_Line
                 (Line, "+CGREG", Network, Found);
            end if;
            if Found then
               M.Reading.Packet := Network;
               Refresh_State (M);
            end if;
         when Keel.Telephony.AT_Syntax.Signal_Quality =>
            Keel.Telephony.Parse_Signal_Line (Line, Signal, Found);
            if Found then
               M.Reading.Signal := Signal;
            end if;
         when Keel.Telephony.AT_Syntax.Shutdown =>
            M.Reading.State := Failed;
         when others =>
            null;
      end case;
   end Handle_URC_State;

   procedure Finish
     (M : in out Handle; S : Status; Final : Outcome; Error_Code : Natural := 0)
   is
      Updated : Status := S;
      Final_Value : Outcome := Final;
      Parsed : Boolean := False;
      SIM : Keel.Telephony.SIM_State;
      Network : Keel.Telephony.Network_State;
      Signal : Keel.Telephony.Signal_Quality;
      Result_Overflow : constant Boolean :=
        M.Info_Overflow
        or else M.Info_Last > Keel.Telephony.AT_Syntax.Max_Line_Length;
   begin
      if not M.Active then
         return;
      end if;
      if Final = Succeeded and then not Result_Overflow then
         case M.Current.Purpose is
            when SIM_Status =>
               Keel.Telephony.Parse_SIM_Line
                 (M.Info (1 .. M.Info_Last), SIM, Parsed);
               if Parsed then
                  M.Reading.SIM := SIM;
                  Refresh_State (M);
                  if SIM /= Keel.Telephony.Ready then
                     Updated := SIM_Not_Ready;
                  end if;
               else
                  Updated := Malformed_Response;
               end if;
            when Circuit_Registration =>
               Keel.Telephony.Parse_Registration_Line
                 (M.Info (1 .. M.Info_Last), "+CREG", Network, Parsed);
               if Parsed then
                  M.Reading.Circuit := Network;
               else
                  Updated := Malformed_Response;
               end if;
            when Packet_Registration =>
               if Keel.Telephony.Starts_With
                 (M.Info (1 .. M.Info_Last), "+CEREG:")
               then
                  Keel.Telephony.Parse_Registration_Line
                    (M.Info (1 .. M.Info_Last), "+CEREG", Network, Parsed);
               else
                  Keel.Telephony.Parse_Registration_Line
                    (M.Info (1 .. M.Info_Last), "+CGREG", Network, Parsed);
               end if;
               if Parsed then
                  M.Reading.Packet := Network;
                  Refresh_State (M);
                  if not Keel.Telephony.Is_Registered (Network) then
                     Updated := Not_Registered;
                  end if;
               else
                  Updated := Malformed_Response;
               end if;
            when Signal_Quality =>
               Keel.Telephony.Parse_Signal_Line
                 (M.Info (1 .. M.Info_Last), Signal, Parsed);
               if Parsed then
                  M.Reading.Signal := Signal;
               else
                  Updated := Malformed_Response;
               end if;
            when others =>
               null;
         end case;
         if Updated = Malformed_Response then
            Final_Value := Rejected;
         end if;
      elsif Final = Succeeded and then Result_Overflow then
         Updated := Overflow;
         Final_Value := Too_Long;
      end if;
      M.Completed := (Result_Status => Updated, Final => Final_Value,
                      Purpose => M.Current.Purpose,
                      Error_Code => Error_Code,
                      Info_Length => M.Info_Last,
                      Overflow => Result_Overflow);
      M.Completed_Ready := True;
      M.Active := False;
      if Updated in Timeout | Failed then
         M.Queue_Count := 0;
         M.Reading.State := Failed;
         Reader.Reset (M.Lines);
      end if;
      if Updated = Not_Supported then
         M.Queue_Count := 0;
         Reader.Reset (M.Lines);
      end if;
      if Final_Value /= Succeeded then
         Add (M.Stats.Errors);
      end if;
   end Finish;

   procedure Fail (M : in out Handle; S : Status) is
   begin
      M.Reading.State := Failed;
      M.Queue_Count := 0;
      if M.Active and then not M.Completed_Ready then
         Finish (M, S, Transport_Error);
      else
         M.Active := False;
      end if;
      Reader.Reset (M.Lines);
      M.Tx_Next := 1;
      M.Tx_Last := 0;
   end Fail;

   procedure Process_Line (M : in out Handle; Line : String; Now : Keel.Time.Time) is
      Kind : Keel.AT_Replies.Kind;
      N : Natural;
      Found : Boolean;
   begin
      Add (M.Stats.Lines);
      if Line'Length = 0 then
         return;
      end if;
      if M.Active and then Line = M.Current.Text (1 .. M.Current.Last) then
         return;
      end if;
      Kind := Keel.AT_Replies.Classify
        (Line, (if M.Active
                then M.Current.Tag (1 .. M.Current.Tag_Last) else ""));
      if M.Discard_Final then
         --  An oversized result has completed. Its remaining information
         --  and final code must not contaminate the next command. Keep
         --  genuine unsolicited state updates while waiting for the end.
         if Keel.Telephony.AT_Syntax.Is_Unsolicited (Line) then
            Append_URC (M, Line, False);
            Handle_URC_State (M, Line);
         end if;
         if Keel.AT_Replies.Is_Final (Kind) or else Kind = Keel.AT_Replies.Prompt then
            M.Discard_Final := False;
         end if;
         return;
      end if;
      case Kind is
         when Keel.AT_Replies.Ok =>
            if M.Active then
               Finish (M, Ok, Succeeded);
            else
               Add (M.Stats.Dropped);
            end if;
         when Keel.AT_Replies.Error =>
            if M.Active then
               Finish (M, Modem_Error, Rejected);
            else
               Add (M.Stats.Dropped);
            end if;
         when Keel.AT_Replies.Error_Code =>
            Keel.AT_Replies.Error_Number (Line, N, Found);
            if M.Active then
               Finish (M, Modem_Error, Numbered,
                       (if Found then N else 0));
            else
               Add (M.Stats.Dropped);
            end if;
         when Keel.AT_Replies.Prompt =>
            if M.Active then
               Finish (M, Not_Supported, Unsupported);
            else
               Add (M.Stats.Dropped);
            end if;
         when Keel.AT_Replies.Information =>
            --  Classify matched this line to the active command's tag.
            --  Even a known URC tag is a command reply in this context.
            if M.Active then
               Append_Info (M, Line);
            elsif Keel.Telephony.AT_Syntax.Is_Unsolicited (Line) then
               Append_URC (M, Line, False);
               Handle_URC_State (M, Line);
            else
               Append_URC (M, Line, False);
            end if;
         when Keel.AT_Replies.Unsolicited =>
            Append_URC (M, Line, False);
            Handle_URC_State (M, Line);
         when Keel.AT_Replies.Text =>
            if Keel.Telephony.AT_Syntax.Is_Unsolicited (Line) then
               Append_URC (M, Line, False);
               Handle_URC_State (M, Line);
            elsif M.Active then
               Append_Info (M, Line);
            elsif Keel.Telephony.AT_Syntax.Valid_Command (Line) then
               null;
            else
               Append_URC (M, Line, False);
            end if;
         when others =>
            null;
      end case;
      if M.Active and then Now - M.Started
        >= Keel.Time.Milliseconds (M.Current.Timeout_Ms)
      then
         Add (M.Stats.Timeouts);
         Finish (M, Timeout, Expired);
         M.Reading.State := Failed;
         Reader.Reset (M.Lines);
      end if;
      if M.Reading.State = Failed then
         M.Queue_Count := 0;
         if M.Active then
            Finish (M, Modem_Error, Rejected);
         end if;
      end if;
   end Process_Line;

   procedure Start_Next (M : in out Handle; Now : Keel.Time.Time) is
   begin
      if M.Active or else M.Completed_Ready
        or else M.Queue_Count = 0 or else M.Reading.State = Failed
      then
         return;
      end if;
      Pop (M, M.Current);
      M.Started := Now;
      M.Active := True;
      M.Info_Last := 0;
      M.Info_Overflow := False;
      M.Tx_Next := 1;
      M.Tx_Last := M.Current.Last + 1;
      for I in 1 .. M.Current.Last loop
         M.Tx (I) := M.Current.Text (I);
      end loop;
      M.Tx (M.Tx_Last) := CR;
   end Start_Next;

   procedure Open (M : in out Handle; Stat : out Status) is
      Slot : Command_Slot;
      Found : Boolean;
      Queued : Boolean;
   begin
      if M.Reading.State /= Closed then
         Stat := In_Use;
         return;
      end if;
      if not Is_Open then
         Stat := Not_Open;
         return;
      end if;
      Reset (M);
      M.Reading.State := Probing;
      Make_Slot ("AT", Probe, Default_Timeout_Ms, Slot, Found);
      Enqueue (M, Slot, Queued);
      Make_Slot ("ATE0", Echo_Off, Default_Timeout_Ms, Slot, Found);
      Enqueue (M, Slot, Queued);
      Make_Slot ("AT+CPIN?", SIM_Status, Default_Timeout_Ms, Slot, Found);
      Enqueue (M, Slot, Queued);
      Make_Slot ("AT+CREG?", Circuit_Registration, Default_Timeout_Ms, Slot, Found);
      Enqueue (M, Slot, Queued);
      Make_Slot ("AT+CGREG?", Packet_Registration, Default_Timeout_Ms, Slot, Found);
      Enqueue (M, Slot, Queued);
      Make_Slot ("AT+CSQ", Signal_Quality, Default_Timeout_Ms, Slot, Found);
      Enqueue (M, Slot, Queued);
      Stat := Ok;
   end Open;

   procedure Close (M : in out Handle; Stat : out Status) is
   begin
      Reset (M);
      Stat := Ok;
   end Close;

   procedure Submit
     (M : in out Handle; Command : String; Stat : out Status;
      Purpose : Command_Purpose := User;
      Timeout_Ms : Positive := Default_Timeout_Ms)
   is
      Slot : Command_Slot;
      Found : Boolean;
      Queued : Boolean;
   begin
      if M.Reading.State = Closed then
         Stat := Not_Open;
         return;
      end if;
      if M.Reading.State = Failed then
         Stat := Not_Ready;
         return;
      end if;
      if Command'Length > Max_Command
        or else Command'Length > Keel.Telephony.AT_Syntax.Max_Line_Length
      then
         Stat := Invalid_Config;
         return;
      end if;
      declare
         Normalized : constant String (1 .. Command'Length) := Command;
      begin
         if not Keel.Telephony.AT_Syntax.Valid_Command (Normalized) then
            Stat := Invalid_Config;
            return;
         end if;
         Make_Slot (Normalized, Purpose, Timeout_Ms, Slot, Found);
         if not Found then
            Stat := Invalid_Config;
            return;
         end if;
         Enqueue (M, Slot, Queued);
         Stat := (if Queued then Ok else No_Resources);
      end;
   end Submit;

   procedure Step (M : in out Handle; Now : Keel.Time.Time; Stat : out Status) is
      Buffer : String (1 .. Read_Budget);
      Last : Natural := 0;
      Sent : Natural := 0;
      Read_Stat, Write_Stat : Status;
      C : Character;
      Line : String (1 .. Max_Line);
      Line_Last : Natural;
      Complete, Line_Too_Long : Boolean;
      Pos : Natural;
   begin
      Stat := Ok;
      if M.Reading.State = Closed then
         Stat := Not_Open;
         return;
      end if;
      if not Is_Open then
         Fail (M, Io_Error);
         Stat := Io_Error;
         return;
      end if;
      if M.Active and then Now - M.Started
        >= Keel.Time.Milliseconds (M.Current.Timeout_Ms)
      then
         Add (M.Stats.Timeouts);
         Finish (M, Timeout, Expired);
         M.Reading.State := Failed;
         Reader.Reset (M.Lines);
      end if;
      if M.Reading.State = Failed then
         Stat := Failed;
         return;
      end if;
      if M.Tx_Next <= M.Tx_Last then
         Write (M.Tx (M.Tx_Next .. M.Tx_Last), Sent, Write_Stat);
         if Write_Stat not in Ok | Would_Block
           or else Sent > M.Tx_Last - M.Tx_Next + 1
         then
            Fail (M, Io_Error);
            Stat := Io_Error;
            return;
         end if;
         Add (M.Stats.Sent, Sent);
         M.Tx_Next := M.Tx_Next + Sent;
      end if;
      Read (Buffer, Last, Read_Stat);
      if Read_Stat not in Ok | Would_Block or else Last > Buffer'Length then
         Fail (M, Io_Error);
         Stat := Io_Error;
         return;
      end if;
      Add (M.Stats.Received, Last);
      Pos := 0;
      while Pos < Last and then M.Reading.State /= Failed loop
         C := Buffer (Buffer'First + Pos);
         Pos := Pos + 1;
         if C = '>' and then Reader.Is_Empty (M.Lines) then
            Line (Line'First) := '>';
            Line_Last := 1;
            Complete := True;
            Line_Too_Long := False;
         else
            Reader.Push (M.Lines, C, Line, Line_Last, Complete, Line_Too_Long);
         end if;
         if Complete then
            if Line_Too_Long then
               --  While draining an oversized result, a further long
               --  line belongs to that result, not to a new command.
               if not M.Discard_Final then
                  if M.Active then
                     M.Info_Overflow := True;
                     M.Discard_Final := True;
                     Finish (M, Overflow, Too_Long);
                  else
                     Add (M.Stats.Dropped);
                     Append_URC (M, "", True);
                  end if;
               end if;
               Reader.Reset (M.Lines);
            else
               Process_Line (M, Line (Line'First .. Line'First + Line_Last - 1), Now);
            end if;
         end if;
      end loop;
      if M.Reading.State = Failed then
         Stat := Failed;
         return;
      end if;
      Start_Next (M, Now);
      if M.Reading.State = Failed then
         Stat := Failed;
      end if;
   end Step;

   procedure Take_Result
     (M : in out Handle; Text : out String; Last : out Natural;
      Result : out Command_Result; Stat : out Status)
   is
   begin
      Last := 0;
      if not M.Completed_Ready then
         Result := (others => <>);
         Stat := Would_Block;
         return;
      end if;
      for I in 1 .. M.Info_Last loop
         Text (Text'First + I - 1) := M.Info (I);
      end loop;
      Last := M.Info_Last;
      Result := M.Completed;
      M.Completed_Ready := False;
      M.Completed.Result_Status := Not_Ready;
      M.Info_Last := 0;
      M.Info_Overflow := False;
      Stat := Ok;
   end Take_Result;

   procedure Next_URC
     (M : in out Handle; Line : out String; Last : out Natural;
      Overflow : out Boolean; Stat : out Status)
   is
      Slot : URC_Slot;
   begin
      Last := 0;
      Overflow := False;
      if M.URC_Count = 0 then
         Stat := Would_Block;
         return;
      end if;
      Take_URC (M, Slot);
      for I in 1 .. Slot.Last loop
         Line (Line'First + I - 1) := Slot.Text (I);
      end loop;
      Last := Slot.Last;
      Overflow := Slot.Overflow;
      Stat := Ok;
   end Next_URC;

   function Is_Open (M : Handle) return Boolean is
     (M.Reading.State /= Closed);
   function State_Of (M : Handle) return Modem_State is
     (M.Reading.State);
   function Reading_Of (M : Handle) return Reading is
     (M.Reading);
   function Pending_Of (M : Handle) return Natural is
     (M.Queue_Count);
   function Active_Of (M : Handle) return Boolean is
     (M.Active);
   function Result_Ready_Of (M : Handle) return Boolean is
     (M.Completed_Ready);
   function URC_Ready_Of (M : Handle) return Natural is
     (M.URC_Count);
   function Counts_Of (M : Handle) return Counts is
     (M.Stats);
end Keel.Device.Modem;
