--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device.Modem: a bounded, polled AT command engine over a UART
--  or another nonblocking byte transport. The backend opens and powers
--  the modem; this handle does not touch GPIO or bus settings. Submit
--  queues a command, Step moves bytes and parses replies, and
--  Take_Result hands the result to storage owned by the caller.
--  Access to the callbacks keeps the engine outside the SPARK proof.
with Keel.Time;
with Keel.Telephony;
with Keel.Telephony.Line_Reader;
with Keel.Telephony.AT_Syntax;
generic
   Max_Command : Positive := 96;
   Max_Info : Positive := 512;
   Max_Pending : Positive := 8;
   Max_URCs : Positive := 8;
   Max_Line : Positive := Keel.Telephony.Max_Line_Length;
   Default_Timeout_Ms : Positive := 2_000;
   with procedure Write
     (Text : String; Sent : out Natural; Stat : out Keel.Telephony.Status);
   with procedure Read
     (Text : out String; Last : out Natural;
      Stat : out Keel.Telephony.Status);
   with function Is_Open return Boolean;
package Keel.Device.Modem
  with SPARK_Mode => Off
is
   use type Keel.Time.Time;
   use type Keel.Time.Time_Span;
   subtype Status is Keel.Telephony.Status;
   subtype Reading is Keel.Telephony.Reading;
   subtype Modem_State is Keel.Telephony.Modem_State;

   type Command_Purpose is
     (User, Probe, Echo_Off, SIM_Status, Circuit_Registration,
      Packet_Registration, Signal_Quality, Identity, Manufacturer,
      Revision, IMEI);

   type Outcome is
     (Succeeded, Rejected, Numbered, Expired, Too_Long,
      Transport_Error, Unsupported);

   type Command_Result is record
      Result_Status : Status := Keel.Telephony.Status'(Keel.Telephony.Not_Ready);
      Final      : Outcome := Keel.Device.Modem.Outcome'(Keel.Device.Modem.Succeeded);
      Purpose    : Command_Purpose := User;
      Error_Code : Natural := 0;
      Info_Length : Natural := 0;
      Overflow   : Boolean := False;
   end record;

   type Counts is record
      Received    : Natural := 0;
      Sent        : Natural := 0;
      Lines       : Natural := 0;
      Dropped     : Natural := 0;
      Timeouts    : Natural := 0;
      Errors      : Natural := 0;
      URC_Dropped : Natural := 0;
   end record;

   type Handle is limited private;

   --  The application has already opened the transport and powered the
   --  module. Open queues AT, ATE0, CPIN, CREG, CGREG and CSQ probes.
   --  The first Step stages AT; the next Step sends it. Nothing waits
   --  for a reply, and the caller takes each completed result first.
   procedure Open (M : in out Handle; Stat : out Status);
   --  Does not close or power down the transport.
   procedure Close (M : in out Handle; Stat : out Status);

   --  At most Max_Command characters, including AT. No CR or LF is
   --  accepted. Internal purposes parse the command's successful reply
   --  and update Reading_Of. A full queue reports No_Resources.
   procedure Submit
     (M : in out Handle; Command : String; Stat : out Status;
      Purpose : Command_Purpose := User;
      Timeout_Ms : Positive := Default_Timeout_Ms);

   --  Nonblocking. Moves at most 128 received bytes per call, one write
   --  chunk, then starts the next queued command if no result is
   --  waiting. URCs are still parsed while a result is waiting.
   procedure Step (M : in out Handle; Now : Keel.Time.Time; Stat : out Status)
     with Pre => Now <= Keel.Time.Max_Clock;

   --  Would_Block if no completed command is waiting. On success Text
   --  receives the raw information lines with LF separators. Last is
   --  their length, possibly zero. The caller supplies at least
   --  Max_Info characters. Taking a result frees the next command.
   procedure Take_Result
     (M : in out Handle; Text : out String; Last : out Natural;
      Result : out Command_Result; Stat : out Status)
     with Pre => Text'Length >= Max_Info;

   --  The oldest pending URC, without CR/LF. Last is zero for an
   --  oversized line, whose Overflow flag is true. Would_Block if empty.
   --  A full URC queue drops the newest line and increments Counts.
   procedure Next_URC
     (M : in out Handle; Line : out String; Last : out Natural;
      Overflow : out Boolean; Stat : out Status)
     with Pre => Line'Length >= Max_Line;

   function Is_Open (M : Handle) return Boolean;
   function State_Of (M : Handle) return Modem_State;
   function Reading_Of (M : Handle) return Reading;
   function Pending_Of (M : Handle) return Natural;
   function Active_Of (M : Handle) return Boolean;
   function Result_Ready_Of (M : Handle) return Boolean;
   function URC_Ready_Of (M : Handle) return Natural;
   function Counts_Of (M : Handle) return Counts;

private
   Max_Tag : constant := 16;
   Max_Tx : constant := 129;
   Read_Budget : constant := 128;
   pragma Compile_Time_Error
     (Max_Line > Keel.Telephony.Max_Line_Length,
      "AT line buffers are at most 256 characters");
   pragma Compile_Time_Error
     (Max_Command > 128, "command buffer is at most 128 characters");
   pragma Compile_Time_Error
     (Max_Info > 4_096 or else Max_Pending > 255
      or else Max_URCs > 64,
      "modem buffers must stay small and statically bounded");
   pragma Compile_Time_Error
     (Max_Pending < 6, "Open needs room for six probes");

   package Reader is new Keel.Telephony.Line_Reader (Max_Line);

   subtype Tag_Length is Natural range 0 .. Max_Tag;
   subtype Command_Length is Natural range 0 .. Max_Command;
   subtype Info_Length is Natural range 0 .. Max_Info;
   subtype Queue_Index is Positive range 1 .. Max_Pending;
   subtype URC_Index is Positive range 1 .. Max_URCs;

   type Command_Slot is record
      Text        : String (1 .. Max_Command);
      Last        : Command_Length := 0;
      Tag         : String (1 .. Max_Tag);
      Tag_Last    : Tag_Length := 0;
      Purpose     : Command_Purpose := User;
      Timeout_Ms  : Positive := Default_Timeout_Ms;
   end record;

   type Command_Queue is array (Queue_Index) of Command_Slot;
   type URC_Slot is record
      Text     : String (1 .. Max_Line);
      Last     : Natural range 0 .. Max_Line := 0;
      Overflow : Boolean := False;
   end record;
   type URC_Queue is array (URC_Index) of URC_Slot;

   type Handle is limited record
      Queue       : Command_Queue;
      Queue_Head  : Queue_Index := 1;
      Queue_Count : Natural range 0 .. Max_Pending := 0;
      Current     : Command_Slot;
      Active      : Boolean := False;
      Started     : Keel.Time.Time := 0;
      Completed   : Command_Result;
      Completed_Ready : Boolean := False;
      Info        : String (1 .. Max_Info);
      Info_Last   : Info_Length := 0;
      Info_Overflow : Boolean := False;
      Discard_Final : Boolean := False;
      URCS        : URC_Queue;
      URC_Head    : URC_Index := 1;
      URC_Count   : Natural range 0 .. Max_URCs := 0;
      Lines       : Reader.Reader;
      Tx          : String (1 .. Max_Tx);
      Tx_Next     : Natural range 1 .. Max_Tx + 1 := 1;
      Tx_Last     : Natural range 0 .. Max_Tx := 0;
      Reading     : Keel.Telephony.Reading := Keel.Telephony.No_Reading;
      Stats       : Counts := (others => <>);
   end record;
end Keel.Device.Modem;
