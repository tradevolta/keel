--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.Coprocessor_Link (experimental): the Ada side of the
--  coprocessor link state machine (docs/design/iot-networking.md
--  sections 8.5 and 8.6), in SPARK and proved. One request is
--  outstanding at a time. Retries are bounded. Sequence numbers
--  match. The state is always one of the defined states. Everything
--  received from the coprocessor is untrusted.
with Interfaces; use Interfaces;
with Keel.Time;
with Keel.Net.Coprocessor_Frames; use Keel.Net.Coprocessor_Frames;

package Keel.Net.Coprocessor_Link
  with SPARK_Mode
is
   use type Keel.Time.Time;
   use type Keel.Time.Time_Span;

   Max_Retries : constant := 3;
   Retry_Span  : constant Keel.Time.Time_Span :=
     Keel.Time.Milliseconds (50);

   type Link_Phase is (Down, Handshaking, Ready, Awaiting, Failed);

   type Link is private;

   function Phase_Of (L : Link) return Link_Phase;
   function Seq_Of (L : Link) return Unsigned_16;
   function Retries_Of (L : Link) return Natural
     with Pre  => Valid (L),
          Post => Retries_Of'Result <= Max_Retries;
   function Dropped_Of (L : Link) return Natural;
   function Valid (L : Link) return Boolean;

   procedure Start (L : out Link; Now : Keel.Time.Time)
     with Pre  => Now <= Keel.Time.Max_Clock,
          Post => Valid (L);

   procedure Close (L : in out Link)
     with Pre  => Valid (L),
          Post => Valid (L) and then Phase_Of (L) = Down;

   --  Queue a Request. In_Use: one is already outstanding.
   --  Not_Ready: not Handshaking or Ready.
   procedure Queue_Request
     (L : in out Link; Command : Unsigned_16;
      Payload : Payload_Buffer; Length : Payload_Length;
      Now : Keel.Time.Time; Stat : out Net_Status)
     with Pre  => Valid (L),
          Post => Valid (L);

   --  The frame to clock out, if any. Have is False when idle.
   procedure Outbound
     (L : Link; F : out Frame; Have : out Boolean)
     with Pre => Valid (L);

   --  The outbound Ack has been clocked; a retry of a Request stays
   procedure Note_Sent (L : in out Link)
     with Pre  => Valid (L),
          Post => Valid (L);

   --  A decoded frame from the coprocessor. Duplicate responses are
   --  ignored. An Event produces an Ack in the next Outbound.
   procedure On_Frame
     (L : in out Link; F : Frame; Now : Keel.Time.Time)
     with Pre  => Valid (L),
          Post => Valid (L);

   --  Retry or fail the outstanding request when its deadline passed
   procedure Tick (L : in out Link; Now : Keel.Time.Time)
     with Pre  => Valid (L),
          Post => Valid (L)
                  and then Retries_Of (L) <= Max_Retries;

   --  A dropped decode (bad CRC, length, version, flags)
   procedure Note_Drop (L : in out Link)
     with Pre  => Valid (L),
          Post => Valid (L);

   function Reply_Ready (L : Link) return Boolean
     with Pre => Valid (L);
   procedure Take_Reply
     (L : in out Link; F : out Frame; Have : out Boolean)
     with Pre  => Valid (L),
          Post => Valid (L);

   function Event_Ready (L : Link) return Boolean
     with Pre => Valid (L);
   procedure Take_Event
     (L : in out Link; F : out Frame; Have : out Boolean)
     with Pre  => Valid (L),
          Post => Valid (L);

   function Timed_Out (L : Link) return Boolean
     with Pre => Valid (L);

   procedure Mark_Ready (L : in out Link)
     with Pre  => Valid (L),
          Post => Valid (L);

private
   type Link is record
      Phase     : Link_Phase := Down;
      Next_Seq  : Unsigned_16 := 1;
      Wait_Seq  : Unsigned_16 := 0;
      Tries     : Natural := 0;
      Deadline  : Keel.Time.Time := 0;
      Dropped   : Natural := 0;
      Out_Have  : Boolean := False;
      Out_Frame : Frame;
      Reply_Have : Boolean := False;
      Reply     : Frame;
      Event_Have : Boolean := False;
      Event     : Frame;
      Ack_Have  : Boolean := False;
      Ack_Frame : Frame;
      Last_Event_Seq : Unsigned_16 := 0;
      Have_Event_Seq : Boolean := False;
      Failed    : Boolean := False;
   end record;

   function Phase_Of (L : Link) return Link_Phase is (L.Phase);
   function Seq_Of (L : Link) return Unsigned_16 is (L.Wait_Seq);
   function Retries_Of (L : Link) return Natural is (L.Tries);
   function Dropped_Of (L : Link) return Natural is (L.Dropped);
   function Valid (L : Link) return Boolean is
     (L.Tries <= Max_Retries);
   function Reply_Ready (L : Link) return Boolean is (L.Reply_Have);
   function Event_Ready (L : Link) return Boolean is (L.Event_Have);
   function Timed_Out (L : Link) return Boolean is (L.Failed);
end Keel.Net.Coprocessor_Link;
