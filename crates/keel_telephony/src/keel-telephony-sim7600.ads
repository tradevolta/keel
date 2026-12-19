--  SPDX-License-Identifier: Apache-2.0
--  Keel.Telephony.SIM7600: the SIM7600G-H UART control profile.
--  The board owns UART setup, power key/reset timing and signal levels.
--  This instance expects 115200 8N1 with no flow control by default.
--  It supports SIM/registration/signal control, not voice or PPP yet.
with Keel.Time;
with Keel.Device.Modem;
generic
   with procedure Write
     (Text : String; Sent : out Natural; Stat : out Keel.Telephony.Status);
   with procedure Read
     (Text : out String; Last : out Natural;
      Stat : out Keel.Telephony.Status);
   with function Is_Open return Boolean;
package Keel.Telephony.SIM7600
  with SPARK_Mode => Off
is
   Command_Limit : constant := 96;
   Info_Limit : constant := 512;
   Line_Limit : constant := 256;
   Pending_Limit : constant := 8;
   URC_Limit : constant := 8;
   Timeout_Default_Ms : constant := 2_000;

   package Core is new Keel.Device.Modem
     (Max_Command => Command_Limit,
      Max_Info => Info_Limit,
      Max_Pending => Pending_Limit,
      Max_URCs => URC_Limit,
      Max_Line => Line_Limit,
      Default_Timeout_Ms => Timeout_Default_Ms,
      Write => Write, Read => Read, Is_Open => Is_Open);

   subtype Handle is Core.Handle;
   subtype Status is Core.Status;
   subtype Reading is Core.Reading;
   subtype Modem_State is Core.Modem_State;
   subtype Command_Result is Core.Command_Result;
   subtype Command_Purpose is Core.Command_Purpose;
   subtype Outcome is Core.Outcome;
   subtype Counts is Core.Counts;

   procedure Open (M : in out Handle; Stat : out Status)
     renames Core.Open;
   procedure Close (M : in out Handle; Stat : out Status)
     renames Core.Close;
   procedure Submit
     (M : in out Handle; Command : String; Stat : out Status;
      Purpose : Command_Purpose := Core.User;
      Timeout_Ms : Positive := Timeout_Default_Ms)
     renames Core.Submit;
   procedure Step (M : in out Handle; Now : Keel.Time.Time; Stat : out Status)
     renames Core.Step;
   procedure Take_Result
     (M : in out Handle; Text : out String; Last : out Natural;
      Result : out Command_Result; Stat : out Status)
     renames Core.Take_Result;
   procedure Next_URC
     (M : in out Handle; Line : out String; Last : out Natural;
      Overflow : out Boolean; Stat : out Status)
     renames Core.Next_URC;

   function Is_Open (M : Handle) return Boolean renames Core.Is_Open;
   function State_Of (M : Handle) return Modem_State renames Core.State_Of;
   function Reading_Of (M : Handle) return Reading renames Core.Reading_Of;
   function Pending_Of (M : Handle) return Natural renames Core.Pending_Of;
   function Active_Of (M : Handle) return Boolean renames Core.Active_Of;
   function Result_Ready_Of (M : Handle) return Boolean
     renames Core.Result_Ready_Of;
   function URC_Ready_Of (M : Handle) return Natural renames Core.URC_Ready_Of;
   function Counts_Of (M : Handle) return Counts renames Core.Counts_Of;
end Keel.Telephony.SIM7600;
