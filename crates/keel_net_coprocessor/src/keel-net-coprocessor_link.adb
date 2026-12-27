--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.Coprocessor_Link
  with SPARK_Mode
is

   procedure Bump_Seq (L : in out Link)
     with Pre  => Valid (L),
          Post => Valid (L)
   is
   begin
      if L.Next_Seq = Unsigned_16'Last then
         L.Next_Seq := 1;
      else
         L.Next_Seq := L.Next_Seq + 1;
      end if;
   end Bump_Seq;

   procedure Arm (L : in out Link; Now : Keel.Time.Time)
     with Pre  => Valid (L) and then Now <= Keel.Time.Max_Clock,
          Post => Valid (L)
   is
   begin
      L.Deadline := Now + Retry_Span;
   end Arm;

   procedure Start (L : out Link; Now : Keel.Time.Time) is
   begin
      L.Phase := Handshaking;
      L.Next_Seq := 1;
      L.Wait_Seq := 0;
      L.Tries := 0;
      L.Deadline := 0;
      L.Dropped := 0;
      L.Out_Have := False;
      L.Out_Frame := (Kind => Request, Seq => 0, Command => 0,
                      Length => 0, Payload => [others => 0]);
      L.Reply_Have := False;
      L.Reply := L.Out_Frame;
      L.Event_Have := False;
      L.Event := L.Out_Frame;
      L.Ack_Have := False;
      L.Ack_Frame := L.Out_Frame;
      L.Last_Event_Seq := 0;
      L.Have_Event_Seq := False;
      L.Failed := False;
      Arm (L, Now);
   end Start;

   procedure Close (L : in out Link) is
   begin
      L.Phase := Down;
      L.Out_Have := False;
      L.Reply_Have := False;
      L.Event_Have := False;
      L.Ack_Have := False;
      L.Tries := 0;
      L.Failed := False;
   end Close;

   procedure Queue_Request
     (L : in out Link; Command : Unsigned_16;
      Payload : Payload_Buffer; Length : Payload_Length;
      Now : Keel.Time.Time; Stat : out Net_Status)
   is
   begin
      if L.Phase = Down or else L.Phase = Failed then
         Stat := Not_Open;
         return;
      end if;
      if L.Phase = Awaiting or else L.Out_Have then
         Stat := In_Use;
         return;
      end if;
      L.Wait_Seq := L.Next_Seq;
      Bump_Seq (L);
      L.Out_Frame :=
        (Kind => Request, Seq => L.Wait_Seq, Command => Command,
         Length => Length, Payload => Payload);
      L.Out_Have := True;
      L.Tries := 0;
      L.Phase := Awaiting;
      L.Reply_Have := False;
      if Now <= Keel.Time.Max_Clock then
         Arm (L, Now);
      end if;
      Stat := Ok;
   end Queue_Request;

   procedure Outbound
     (L : Link; F : out Frame; Have : out Boolean) is
   begin
      F := (Kind => Request, Seq => 0, Command => 0, Length => 0,
            Payload => [others => 0]);
      if L.Ack_Have then
         F := L.Ack_Frame;
         Have := True;
      elsif L.Out_Have then
         F := L.Out_Frame;
         Have := True;
      else
         Have := False;
      end if;
   end Outbound;

   procedure Note_Sent (L : in out Link) is
   begin
      L.Ack_Have := False;
   end Note_Sent;

   procedure On_Frame
     (L : in out Link; F : Frame; Now : Keel.Time.Time)
   is
      pragma Unreferenced (Now);
   begin
      case F.Kind is
         when Response | Ack | Nak =>
            if L.Phase = Awaiting and then F.Seq = L.Wait_Seq then
               L.Reply := F;
               L.Reply_Have := True;
               L.Out_Have := False;
               L.Tries := 0;
               --  Handshake completes when the backend sees Hello
               L.Phase := Ready;
            end if;
         when Event =>
            if L.Have_Event_Seq and then F.Seq = L.Last_Event_Seq then
               null;  --  duplicate: Ack again, do not deliver twice
            elsif not L.Event_Have then
               L.Event := F;
               L.Event_Have := True;
               L.Last_Event_Seq := F.Seq;
               L.Have_Event_Seq := True;
            end if;
            L.Ack_Frame :=
              (Kind => Ack, Seq => F.Seq, Command => F.Command,
               Length => 0, Payload => [others => 0]);
            L.Ack_Have := True;
         when Request =>
            --  The MCU does not accept requests
            if L.Dropped < Natural'Last then
               L.Dropped := L.Dropped + 1;
            end if;
      end case;
   end On_Frame;

   procedure Tick (L : in out Link; Now : Keel.Time.Time) is
   begin
      if L.Phase /= Awaiting or else not L.Out_Have then
         return;
      end if;
      if Now < L.Deadline then
         return;
      end if;
      if L.Tries >= Max_Retries then
         L.Phase := Failed;
         L.Failed := True;
         L.Out_Have := False;
         return;
      end if;
      L.Tries := L.Tries + 1;
      if Now <= Keel.Time.Max_Clock then
         Arm (L, Now);
      end if;
   end Tick;

   procedure Note_Drop (L : in out Link) is
   begin
      if L.Dropped < Natural'Last then
         L.Dropped := L.Dropped + 1;
      end if;
   end Note_Drop;

   procedure Take_Reply
     (L : in out Link; F : out Frame; Have : out Boolean) is
   begin
      F := L.Reply;
      Have := L.Reply_Have;
      L.Reply_Have := False;
   end Take_Reply;

   procedure Take_Event
     (L : in out Link; F : out Frame; Have : out Boolean) is
   begin
      F := L.Event;
      Have := L.Event_Have;
      L.Event_Have := False;
   end Take_Event;

   procedure Mark_Ready (L : in out Link) is
   begin
      if L.Phase = Handshaking or else L.Phase = Awaiting then
         L.Phase := Ready;
      end if;
   end Mark_Ready;
end Keel.Net.Coprocessor_Link;
