--  SPDX-License-Identifier: Apache-2.0
with Board;
with Can_Port;     use Can_Port;
with Commands;     use Commands;
with Console_Log;  use Console_Log;
with Console_Shell;
with Keel.Drivers;
with Station;

package body Node is
   use type Keel.Drivers.Reading_Status;

   Me       : Node_Number := Node_Number (Can_Port.Default_Node);
   Sends    : Boolean := True;
   Watching : Boolean := False;
   Now      : Health;
   Peers    : array (Node_Number) of Peer;
   Other    : Natural := 0;
   Refusals : Natural := 0;
   Shifts   : Natural := 0;
   Beats    : Natural range 0 .. 255 := 0;
   Readings : Natural range 0 .. 15 := 0;

   --  Uptime milliseconds wrap after 24.8 days; times are compared by
   --  their difference modulo the wrap, as in Chapter 1's station
   Wrap : constant Long_Long_Integer :=
     Long_Long_Integer (Natural'Last) + 1;

   function Since (T : Natural) return Natural is
     (Natural ((Long_Long_Integer (Board.Uptime_Ms)
                - Long_Long_Integer (T)) mod Wrap));

   Next_Beat, Next_Air, Next_Check : Natural := 0;

   function Due (T : in out Natural; Every : Natural) return Boolean is
   begin
      if Since (T) < Natural'Last / 2 then
         T := Natural ((Long_Long_Integer (Board.Uptime_Ms)
                        + Long_Long_Integer (Every)) mod Wrap);
         return True;
      end if;
      return False;
   end Due;

   function Number return Node_Number is (Me);
   procedure Set_Number (N : Node_Number) is
   begin
      Me := N;
   end Set_Number;

   procedure Set_Sending (On : Boolean) is
   begin
      Sends := On;
   end Set_Sending;
   function Sending return Boolean is (Sends);

   procedure Set_Watching (On : Boolean) is
   begin
      Watching := On;
   end Set_Watching;

   function Last_Health return Health is (Now);
   function Peer_Of (N : Node_Number) return Peer is (Peers (N));
   function Unrelated return Natural is (Other);
   function Refused return Natural is (Refusals);
   function Changes return Natural is (Shifts);

   procedure Reset is
   begin
      Peers := [others => <>];
      Other := 0;
      Refusals := 0;
      Now := (others => <>);
   end Reset;

   function Two_Hex (B : Byte) return String is
      Digits_16 : constant String := "0123456789abcdef";
   begin
      return [Digits_16 (Natural (B) / 16 + 1),
              Digits_16 (Natural (B) mod 16 + 1)];
   end Two_Hex;

   procedure Show (F : Frame) is
      Line : String (1 .. 60) := [others => ' '];
      Last : Natural;
      Id   : constant String :=
        (case F.Id.Kind is
            when Standard_Format => Hex (Natural (F.Id.Base)),
            when Extended_Format => Hex (Natural (F.Id.Full)) & "x");
   begin
      Last := 3 + Id'Length - 2;
      Line (1 .. Last) := "rx " & Id (Id'First + 2 .. Id'Last);
      Line (Last + 1 .. Last + 5) := " [" & Image (F.Length) & "]";
      Last := Last + 5;
      if F.Remote then
         Line (Last + 1 .. Last + 7) := " remote";
         Last := Last + 7;
      else
         for I in 0 .. F.Length - 1 loop
            Line (Last + 1 .. Last + 3) := " " & Two_Hex (F.Data (I));
            Last := Last + 3;
         end loop;
      end if;
      Console_Shell.Put_Line (Line (1 .. Last));
   end Show;

   procedure Take (F : Frame) is
      K : constant Kind := Kind_Of (F);
   begin
      if Watching then
         Show (F);
      end if;
      if K = Other_Kind or else Node_Of (F) = Me then
         Other := Other + 1;
         return;
      end if;
      declare
         P : Peer renames Peers (Node_Of (F));
      begin
         P.Heard := True;
         P.Heard_Ms := Board.Uptime_Ms;
         P.Frames := P.Frames + 1;
         if K = Sensor_Kind then
            declare
               S : constant Sensors := To_Sensors (F);
            begin
               if P.Has_Air
                 and then S.Sequence /= (P.Air.Sequence + 1) mod 16
               then
                  P.Missed := P.Missed + 1;
               end if;
               P.Air := S;
               P.Has_Air := True;
            end;
         else
            declare
               H : constant Heartbeat := To_Heartbeat (F);
            begin
               if P.Has_Beat
                 and then H.Sequence /= (P.Beat.Sequence + 1) mod 256
               then
                  P.Missed := P.Missed + 1;
               end if;
               P.Beat := H;
               P.Has_Beat := True;
            end;
         end if;
      end;
   end Take;

   function State_Name (S : Error_State) return String is
     (case S is
         when Error_Active  => "error active",
         when Error_Passive => "error passive",
         when Bus_Off       => "bus off");

   --  Read the counters; log a change of state, and restart from
   --  bus-off where the controller doesn't by itself
   procedure Watch_Health is
      Before : constant Error_State := Now.State;
   begin
      Check (Port, Now);
      if Now.State /= Before then
         Shifts := Shifts + 1;
         Log.Warn ("can: " & State_Name (Now.State) & ", TEC "
                   & Image (Now.TEC) & ", REC " & Image (Now.REC));
      end if;
      if Now.State = Bus_Off then
         Restart (Port);
      end if;
   end Watch_Health;

   function Air_Now return Sensors is
      R : constant Station.Readings := Station.Last;
      S : Sensors := (Sequence => Readings, others => <>);
   begin
      if Station.State (Station.BME280).Status = Keel.Drivers.Ok then
         S.Centi_C := R.Air.Centi_C;
         S.Pascals := Natural'Min (R.Air.Pascals, No_Pressure - 1);
         S.Centi_RH := R.Air.Centi_RH;
         S.From := BME280;
      elsif Station.State (Station.SHT40).Status = Keel.Drivers.Ok then
         S.Centi_C := R.SHT_C;
         S.Centi_RH := Natural'Min (R.SHT_RH, No_Humidity - 1);
         S.From := SHT40;
      end if;
      return S;
   end Air_Now;

   procedure Send_Counted (F : Frame) is
      Stat : Status;
   begin
      Send (Port, F, Stat);
      if Stat /= Ok then
         Refusals := Refusals + 1;
      end if;
   end Send_Counted;

   procedure Poll is
      F   : Frame;
      Got : Boolean;
   begin
      if not Is_Open then
         return;
      end if;
      --  At most eight frames a poll, so the shell stays quick
      for I in 1 .. 8 loop
         exit when not Waiting;
         Receive (Port, F, Got);
         exit when not Got;
         Take (F);
      end loop;
      if Due (Next_Check, Check_Ms) then
         Watch_Health;
      end if;
      if not Sends or else Running /= Normal then
         return;
      end if;
      if Due (Next_Beat, Heartbeat_Ms) then
         Send_Counted (Heartbeat_Frame
           (Me, (State     => Now.State,
                 TEC       => Now.TEC,
                 REC       => Now.REC,
                 Uptime_Ms => Board.Uptime_Ms,
                 Sequence  => Beats)));
         Beats := (Beats + 1) mod 256;
      end if;
      if Due (Next_Air, Sensor_Ms) then
         Send_Counted (Sensor_Frame (Me, Air_Now));
         Readings := (Readings + 1) mod 16;
      end if;
   end Poll;

end Node;
