--  SPDX-License-Identifier: Apache-2.0
with Board;
with Can_Port;        use Can_Port;
with Console_Shell;   use Console_Shell;
with Keel;
with Keel.Bus.CAN;    use Keel.Bus.CAN;
with Keel.CLI.Words;  use Keel.CLI.Words;
with Node;
with Telemetry;       use Telemetry;
with Text;            use Text;

package body Can_Commands is
   use type Keel.Status;

   function Arg (Args : Arguments; N : Positive) return String
     renames Keel.CLI.Words.Word;

   --  A hex number of up to Most digits, with or without "0x"; -1 if
   --  the word isn't one
   function Hex_Value (S : String; Most : Positive) return Long_Long_Integer
   is
      F : constant Natural :=
        (if S'Length > 2 and then S (S'First .. S'First + 1) = "0x"
         then S'First + 2 else S'First);
      V : Long_Long_Integer := 0;
   begin
      if S'Last - F + 1 not in 1 .. Most then
         return -1;
      end if;
      for C of S (F .. S'Last) loop
         case C is
            when '0' .. '9' => V := V * 16 + Character'Pos (C) - 48;
            when 'a' .. 'f' => V := V * 16 + Character'Pos (C) - 87;
            when 'A' .. 'F' => V := V * 16 + Character'Pos (C) - 55;
            when others     => return -1;
         end case;
      end loop;
      return V;
   end Hex_Value;

   function State_Name (S : Error_State) return String is
     (case S is
         when Error_Active  => "error active",
         when Error_Passive => "error passive",
         when Bus_Off       => "bus off");

   function Mode_Name (M : Mode) return String is
     (case M is
         when Normal      => "normal",
         when Listen_Only => "listen-only",
         when Loopback    => "loop-back");

   procedure Show_Status is
      H : constant Health := Node.Last_Health;
   begin
      Put_Line (Can_Port.Name);
      if not Is_Open then
         Put_Line ("not started");
         return;
      end if;
      declare
         T : constant Bit_Timing := Timing;
      begin
         Put_Line (Image (Rate) & " bit/s, " & Mode_Name (Running)
                   & ": prescaler " & Image (T.Prescaler) & ", "
                   & Image (Quanta (T)) & " tq, prop "
                   & Image (T.Prop) & ", phase1 " & Image (T.Phase1)
                   & ", phase2 " & Image (T.Phase2) & ", sjw "
                   & Image (T.SJW) & ", sample "
                   & Fixed (Sample_Point (T), 1, 1) & "%");
      end;
      Put_Line ("node " & Image (Natural (Node.Number)) & ", "
                & State_Name (H.State) & ", TEC " & Image (H.TEC)
                & ", REC " & Image (H.REC)
                & (if H.Warning then ", warning" else "")
                & (if Node.Sending then "" else ", not sending"));
      Put_Line (Counts & ", refused " & Image (Node.Refused)
                & ", others " & Image (Node.Unrelated) & ", state changes "
                & Image (Node.Changes));
   end Show_Status;

   procedure Peers is
      Any : Boolean := False;
   begin
      for N in Node_Number loop
         declare
            P : constant Node.Peer := Node.Peer_Of (N);
            Ago : constant Natural := Board.Uptime_Ms - P.Heard_Ms;
         begin
            if P.Heard then
               Any := True;
               Put_Line ("node " & Image (Natural (N)) & ": "
                         & Fixed (Ago / 100, 1, 1) & " s ago"
                         & (if Ago > Node.Silent_Ms then ", silent"
                            else "")
                         & ", " & Image (P.Frames) & " frames, "
                         & Image (P.Missed) & " missed");
               if P.Has_Air then
                  Put_Line ("  "
                    & (if P.Air.Centi_C = No_Temperature then "-- C"
                       else Fixed (P.Air.Centi_C, 2) & " C")
                    & (if P.Air.Centi_RH = No_Humidity then ", -- %RH"
                       else ", " & Fixed (P.Air.Centi_RH, 2) & " %RH")
                    & (if P.Air.Pascals = No_Pressure then ", -- Pa"
                       else ", " & Image (P.Air.Pascals) & " Pa")
                    & (case P.Air.From is
                          when None   => ", no sensor",
                          when BME280 => ", BME280",
                          when SHT40  => ", SHT40"));
               end if;
               if P.Has_Beat then
                  Put_Line ("  " & State_Name (P.Beat.State) & ", TEC "
                            & Image (P.Beat.TEC) & ", REC "
                            & Image (P.Beat.REC) & ", up "
                            & Image (P.Beat.Uptime_Ms / 1_000) & " s");
               end if;
            end if;
         end;
      end loop;
      if not Any then
         Put_Line ("no other node heard");
      end if;
   end Peers;

   --  can start RATE [normal|listen|loopback] [MHZ]
   procedure Start (Args : Arguments) is
      N    : Number;
      OK   : Boolean;
      Run  : Mode := Normal;
      Stat : Keel.Status := Keel.Ok;
   begin
      To_Number (Arg (Args, 3), N, OK);
      if not OK or else N not in Bit_Rate then
         Show_Usage ("can");
         return;
      end if;
      if Count (Args) >= 4 then
         declare
            M : constant String := Arg (Args, 4);
         begin
            if M = "normal" then
               Run := Normal;
            elsif M = "listen" then
               Run := Listen_Only;
            elsif M = "loopback" then
               Run := Loopback;
            else
               Show_Usage ("can");
               return;
            end if;
         end;
      end if;
      if Is_Open then
         Close;
      end if;
      if Count (Args) >= 5 then
         declare
            MHz : Number;
         begin
            To_Number (Arg (Args, 5), MHz, OK);
            if not OK or else MHz not in 1 .. 500 then
               Show_Usage ("can");
               return;
            end if;
            Set_Clock (MHz * 1_000_000, Stat);
         end;
      end if;
      if Stat = Keel.Ok then
         Open (N, Run, Stat);
      end if;
      Node.Reset;
      if Stat /= Keel.Ok then
         Put_Line ("can: " & Lower (Stat'Image)
                   & (if Stat = Keel.Not_Supported
                      then " (no exact timing for that rate)" else ""));
      else
         Show_Status;
      end if;
   end Start;

   --  can send ID [DATA]: ID in hex, an "x" after it for an extended
   --  one; DATA up to 16 hex digits, two a byte
   procedure Send_One (Args : Arguments) is
      Word_Id : constant String := Arg (Args, 3);
      Extended : constant Boolean :=
        Word_Id (Word_Id'Last) = 'x' and then Word_Id'Length > 1;
      Id_Value : constant Long_Long_Integer :=
        Hex_Value (Word_Id (Word_Id'First .. Word_Id'Last
                            - (if Extended then 1 else 0)),
                   (if Extended then 8 else 3));
      F    : Frame;
      Stat : Keel.Bus.CAN.Status;
   begin
      if Id_Value < 0
        or else (Extended and then Id_Value >= 2**29)
        or else (not Extended and then Id_Value >= 2**11)
      then
         Show_Usage ("can");
         return;
      end if;
      F.Id := (if Extended then Ext (Extended_Id (Id_Value))
               else Std (Standard_Id (Id_Value)));
      if Count (Args) >= 4 then
         declare
            D : constant String := Arg (Args, 4);
         begin
            if D'Length mod 2 /= 0 or else D'Length > 16 then
               Show_Usage ("can");
               return;
            end if;
            F.Length := D'Length / 2;
            for I in 0 .. F.Length - 1 loop
               declare
                  B : constant Long_Long_Integer :=
                    Hex_Value (D (D'First + 2 * I .. D'First + 2 * I + 1),
                               2);
               begin
                  if B < 0 then
                     Show_Usage ("can");
                     return;
                  end if;
                  F.Data (I) := Byte (B);
               end;
            end loop;
         end;
      end if;
      if not Sendable (F.Id) then
         Put_Line ("can: the seven top identifier bits are all 1");
         return;
      end if;
      Send (Port, F, Stat);
      Put_Line ("send: " & Lower (Stat'Image));
   end Send_One;

   --  The self-test: restart in loop-back, send three frames, and
   --  compare what comes back; then start again as before
   procedure Test is
      Tests : constant array (1 .. 3) of Frame :=
        [(Id => Std (16#123#), Remote => False, Length => 3,
          Data => [16#C0#, 16#FF#, 16#EE#, others => 0]),
         (Id => Ext (16#1ABC_DEF#), Remote => False, Length => 8,
          Data => [1, 2, 3, 4, 5, 6, 7, 8]),
         (Id => Std (16#7EF#), Remote => True, Length => 0,
          Data => [others => 0])];
      Was_Rate : constant Bit_Rate := Rate;
      Was_Mode : constant Mode := Running;
      Stat     : Keel.Status;
      Sent     : Keel.Bus.CAN.Status;
      F        : Frame;
      Got      : Boolean;
      Good     : Natural := 0;
      Was_Sending : constant Boolean := Node.Sending;
   begin
      Node.Set_Sending (False);
      Close;
      Open (Was_Rate, Loopback, Stat);
      if Stat /= Keel.Ok then
         Put_Line ("can: " & Lower (Stat'Image));
         return;
      end if;
      for T of Tests loop
         Send (Port, T, Sent);
         Got := False;
         for Try in 1 .. 1_000 loop
            Receive (Port, F, Got);
            exit when Got;
         end loop;
         if Sent = Ok and then Got and then F = T then
            Good := Good + 1;
         end if;
      end loop;
      Put_Line ("loop-back: " & Image (Good) & " of 3 frames came back");
      Close;
      Open (Was_Rate, Was_Mode, Stat);
      Node.Set_Sending (Was_Sending);
      if Stat /= Keel.Ok then
         Put_Line ("can: " & Lower (Stat'Image));
      end if;
   end Test;

   procedure Can (Args : Arguments) is
      Sub : constant String :=
        (if Count (Args) >= 2 then Arg (Args, 2) else "status");
      N   : Number;
      OK  : Boolean;
   begin
      if Sub = "status" then
         Show_Status;
      elsif Sub = "peers" then
         Peers;
      elsif Sub = "start" and then Count (Args) >= 3 then
         Start (Args);
      elsif not Is_Open then
         Put_Line ("can: not started; try can start 125000");
      elsif Sub = "send" and then Count (Args) >= 3 then
         Send_One (Args);
      elsif Sub = "test" then
         Test;
      elsif Sub = "watch" and then Count (Args) = 3 then
         Node.Set_Watching (Arg (Args, 3) = "on");
      elsif Sub = "telemetry" and then Count (Args) = 3 then
         Node.Set_Sending (Arg (Args, 3) = "on");
      elsif Sub = "node" and then Count (Args) = 3 then
         To_Number (Arg (Args, 3), N, OK);
         if OK and then N in 1 .. 15 then
            Node.Set_Number (Node_Number (N));
         else
            Show_Usage ("can");
         end if;
      else
         Show_Usage ("can");
      end if;
   end Can;

   procedure Register is
      Stat : Keel.Status;
   begin
      Console_Shell.Register
        ("can", "can [status|peers|start RATE [normal|listen|loopback]"
         & " [MHZ]|send ID [DATA]|test|watch on|off|telemetry on|off"
         & "|node N]", Can'Access, Stat);
      pragma Assert (Stat = Keel.Ok);
   end Register;
end Can_Commands;
