--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.Backend is
   use Keel.Net.Rings;

   --  The most bytes moved per primitive call
   Chunk_Size : constant := 512;

   function Usable (B : Backend_Handle'Class; Slot : Socket_Slot)
     return Boolean is
     (Slot /= No_Slot and then B.Slots (Slot).Bound);

   procedure Put_Header
     (H : out Byte_Array; Size : Natural; Addr : IPv4_Address;
      Port : Port_Number) is
   begin
      H (H'First)     := Byte (Size / 256);
      H (H'First + 1) := Byte (Size mod 256);
      for I in 1 .. 4 loop
         H (H'First + 1 + I) := Addr (I);
      end loop;
      H (H'First + 6) := Byte (Natural (Port) / 256);
      H (H'First + 7) := Byte (Natural (Port) mod 256);
   end Put_Header;

   procedure Service_TCP (B : in out Backend_Handle'Class; S : Valid_Slot) is
      E : Slot_Entry renames B.Slots (S);
      Chunk : Byte_Array (0 .. Chunk_Size - 1);
      Got, Taken, Sent : Natural;
      St : Net_Status;
   begin
      --  Received bytes into the caller's buffer, while it has room
      loop
         declare
            Room : constant Natural :=
              Natural'Min (Space (E.Rx_Ring, E.Rx'Length), Chunk_Size);
         begin
            exit when Room = 0;
            Pull (B, S, Chunk (0 .. Room - 1), Got, St);
            exit when St /= Ok or else Got = 0;
            Put (E.Rx_Ring, E.Rx.all, Chunk (0 .. Got - 1), Taken);
            exit when Got < Room;
         end;
      end loop;
      --  Then the state, so a close is seen after the last bytes
      Slot_State (B, S, E.State, E.Reason);
      --  Queued bytes out, while the hardware takes them
      while E.State = Connected and then E.Tx_Ring.Count > 0 loop
         Peek (E.Tx_Ring, E.Tx.all, Chunk, Got);
         Push (B, S, Chunk (0 .. Got - 1), Sent, St);
         exit when St /= Ok or else Sent = 0;
         Drop (E.Tx_Ring, E.Tx'Length, Natural'Min (Sent, Got));
         exit when Sent < Got;
      end loop;
   end Service_TCP;

   procedure Service_UDP (B : in out Backend_Handle'Class; S : Valid_Slot) is
      E : Slot_Entry renames B.Slots (S);
      Size, Got, Taken : Natural;
      From : IPv4_Address;
      Port : Port_Number;
      St : Net_Status;
   begin
      Slot_State (B, S, E.State, E.Reason);
      --  Datagrams in, whole, while they fit
      loop
         Pending_Datagram (B, S, Size);
         exit when Size = 0;
         if Size + Datagram_Header > E.Rx'Length then
            --  Can never fit: take it and drop it
            declare
               Sink : Byte_Array (0 .. 0);
            begin
               Pull_Datagram (B, S, Sink, Got, From, Port, St);
            end;
            exit when St /= Ok;
         else
            exit when Space (E.Rx_Ring, E.Rx'Length) < Size + Datagram_Header;
            declare
               Gram : Byte_Array (0 .. Size + Datagram_Header - 1);
            begin
               Pull_Datagram (B, S, Gram (Datagram_Header .. Gram'Last), Got,
                              From, Port, St);
               exit when St /= Ok;
               Put_Header (Gram (0 .. Datagram_Header - 1), Got, From, Port);
               Put (E.Rx_Ring, E.Rx.all, Gram (0 .. Datagram_Header + Got - 1),
                    Taken);
            end;
         end if;
      end loop;
      --  Datagrams out, oldest first
      while E.Tx_Ring.Count >= Datagram_Header loop
         declare
            H : Byte_Array (0 .. Datagram_Header - 1);
         begin
            Peek (E.Tx_Ring, E.Tx.all, H, Got);
            Size := Natural (H (0)) * 256 + Natural (H (1));
            declare
               Gram : Byte_Array (0 .. Datagram_Header + Size - 1);
            begin
               Peek (E.Tx_Ring, E.Tx.all, Gram, Got);
               Push_Datagram
                 (B, S, Gram (Datagram_Header .. Gram'Last),
                  [Gram (2), Gram (3), Gram (4), Gram (5)],
                  Port_Number (Natural (Gram (6)) * 256 + Natural (Gram (7))),
                  St);
               exit when St = Would_Block;
               --  Sent, or refused for good: either way it leaves
               Drop (E.Tx_Ring, E.Tx'Length, Gram'Length);
            end;
         end;
      end loop;
   end Service_UDP;

   procedure Service (B : in out Backend_Handle'Class) is
   begin
      for S in Valid_Slot loop
         if B.Slots (S).Bound then
            case B.Slots (S).Kind is
               when TCP => Service_TCP (B, S);
               when UDP => Service_UDP (B, S);
            end case;
         end if;
      end loop;
   end Service;

   procedure Mark_Open (B : in out Backend_Handle'Class; Config : Settings) is
   begin
      B.Opened := True;
      B.Config := Config;
   end Mark_Open;

   procedure Mark_Closed (B : in out Backend_Handle'Class) is
   begin
      B.Opened := False;
      B.Link := Link_Down;
      B.Address := Any_Address;
      B.Slots := [others => <>];
   end Mark_Closed;

   procedure Set_Link_State
     (B : in out Backend_Handle'Class; Link : Link_State;
      Address : IPv4_Address) is
   begin
      B.Link := Link;
      B.Address := Address;
   end Set_Link_State;

   procedure Open_Slot
     (B : in out Backend_Handle'Class; Kind : Transport;
      Rx, Tx : Buffer_Access; Slot : out Socket_Slot;
      Stat : out Net_Status) is
   begin
      Slot := No_Slot;
      if not B.Opened then
         Stat := Not_Open;
         return;
      end if;
      if Rx = null or else Tx = null
        or else Rx'Length not in 1 .. Max_Capacity
        or else Tx'Length not in 1 .. Max_Capacity
        or else (Kind = UDP
                 and then (Rx'Length <= Datagram_Header
                           or else Tx'Length <= Datagram_Header))
      then
         Stat := Invalid_Config;
         return;
      end if;
      Acquire_Slot (B, Kind, Slot, Stat);
      if Stat /= Ok then
         Slot := No_Slot;
         return;
      end if;
      if Slot = No_Slot or else B.Slots (Slot).Bound then
         Slot := No_Slot;
         Stat := No_Resources;
         return;
      end if;
      B.Slots (Slot) :=
        (Bound => True, Kind => Kind, State => Opening, Reason => Ok,
         Rx => Rx, Tx => Tx, Rx_Ring => (0, 0), Tx_Ring => (0, 0));
   end Open_Slot;

   procedure Close_Slot
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      Stat : out Net_Status)
   is
      St : Net_Status;
   begin
      if not Usable (B, Slot) then
         Stat := Not_Open;
         return;
      end if;
      Start_Close (B, Slot, Stat);
      Release_Slot (B, Slot, St);
      if Stat = Ok then
         Stat := St;
      end if;
      B.Slots (Slot) := (others => <>);
   end Close_Slot;

   procedure Connect_Slot
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      To : IPv4_Address; Port : Port_Number; Stat : out Net_Status) is
   begin
      if not Usable (B, Slot) then
         Stat := Not_Open;
      elsif B.Slots (Slot).Kind /= TCP or else Port = 0
        or else To = Any_Address
      then
         Stat := Invalid_Config;
      elsif B.Slots (Slot).State /= Opening then
         Stat := In_Use;
      else
         Start_Connect (B, Slot, To, Port, Stat);
         if Stat = Ok then
            B.Slots (Slot).State := Connecting;
         end if;
      end if;
   end Connect_Slot;

   procedure Listen_Slot
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      Port : Port_Number; Stat : out Net_Status) is
   begin
      if not Usable (B, Slot) then
         Stat := Not_Open;
      elsif B.Slots (Slot).Kind /= TCP or else Port = 0 then
         Stat := Invalid_Config;
      elsif B.Slots (Slot).State /= Opening then
         Stat := In_Use;
      else
         Start_Listen (B, Slot, Port, Stat);
         if Stat = Ok then
            B.Slots (Slot).State := Listening;
         end if;
      end if;
   end Listen_Slot;

   procedure Bind_Slot
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      Port : Port_Number; Stat : out Net_Status) is
   begin
      if not Usable (B, Slot) then
         Stat := Not_Open;
      elsif B.Slots (Slot).Kind /= UDP or else Port = 0 then
         Stat := Invalid_Config;
      else
         Bind_UDP (B, Slot, Port, Stat);
         if Stat = Ok then
            B.Slots (Slot).State := Connected;
         end if;
      end if;
   end Bind_Slot;

   function Failure (E : Slot_Entry) return Net_Status is
     (if E.Reason = Ok then Connection_Reset else E.Reason);

   procedure Slot_Read
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      Data : out Byte_Array; Got : out Natural; Stat : out Net_Status) is
   begin
      Got := 0;
      Data := [others => 0];
      if not Usable (B, Slot) then
         Stat := Not_Open;
         return;
      end if;
      declare
         E : Slot_Entry renames B.Slots (Slot);
      begin
         if E.Kind /= TCP then
            Stat := Invalid_Config;
         elsif E.Rx_Ring.Count > 0 then
            Get (E.Rx_Ring, E.Rx.all, Data, Got);
            Stat := Ok;
         else
            case E.State is
               when Failed => Stat := Failure (E);
               when Closed | Closing => Stat := Connection_Closed;
               when Opening => Stat := Not_Connected;
               when Listening | Connecting | Connected =>
                  Stat := Would_Block;
            end case;
         end if;
      end;
   end Slot_Read;

   procedure Slot_Write
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      Data : Byte_Array; Sent : out Natural; Stat : out Net_Status) is
   begin
      Sent := 0;
      if not Usable (B, Slot) then
         Stat := Not_Open;
         return;
      end if;
      declare
         E : Slot_Entry renames B.Slots (Slot);
      begin
         if E.Kind /= TCP then
            Stat := Invalid_Config;
         elsif E.State = Failed then
            Stat := Failure (E);
         elsif E.State /= Connected then
            Stat := Not_Connected;
         elsif Data'Length = 0 then
            Stat := Ok;
         else
            Put (E.Tx_Ring, E.Tx.all, Data, Sent);
            Stat := (if Sent = 0 then Would_Block else Ok);
         end if;
      end;
   end Slot_Write;

   procedure Slot_Send_To
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      Data : Byte_Array; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status)
   is
      Taken : Natural;
   begin
      if not Usable (B, Slot) then
         Stat := Not_Open;
         return;
      end if;
      declare
         E : Slot_Entry renames B.Slots (Slot);
      begin
         if E.Kind /= UDP or else Port = 0 then
            Stat := Invalid_Config;
         elsif E.State /= Connected then
            Stat := Not_Connected;
         elsif Data'Length + Datagram_Header > E.Tx'Length
           or else Data'Length > 65_507
         then
            --  Larger than the send buffer (or than UDP over IPv4
            --  can carry, RFC 768 and RFC 791): it can never go
            Stat := Protocol_Error;
         elsif Space (E.Tx_Ring, E.Tx'Length) < Data'Length + Datagram_Header
         then
            Stat := Would_Block;
         else
            declare
               H : Byte_Array (0 .. Datagram_Header - 1);
            begin
               Put_Header (H, Data'Length, To, Port);
               Put (E.Tx_Ring, E.Tx.all, H, Taken);
               Put (E.Tx_Ring, E.Tx.all, Data, Taken);
               Stat := Ok;
            end;
         end if;
      end;
   end Slot_Send_To;

   procedure Slot_Receive_From
     (B : in out Backend_Handle'Class; Slot : Socket_Slot;
      Data : out Byte_Array; Got : out Natural;
      From : out IPv4_Address; Port : out Port_Number;
      Stat : out Net_Status) is
   begin
      Got := 0;
      Data := [others => 0];
      From := Any_Address;
      Port := 0;
      if not Usable (B, Slot) then
         Stat := Not_Open;
         return;
      end if;
      declare
         E : Slot_Entry renames B.Slots (Slot);
         H : Byte_Array (0 .. Datagram_Header - 1);
         N, Size : Natural;
      begin
         if E.Kind /= UDP then
            Stat := Invalid_Config;
            return;
         elsif E.Rx_Ring.Count < Datagram_Header then
            Stat := Would_Block;
            return;
         end if;
         Get (E.Rx_Ring, E.Rx.all, H, N);
         Size := Natural (H (0)) * 256 + Natural (H (1));
         From := [H (2), H (3), H (4), H (5)];
         Port := Port_Number (Natural (H (6)) * 256 + Natural (H (7)));
         declare
            Gram : Byte_Array (0 .. Size - 1);
         begin
            Get (E.Rx_Ring, E.Rx.all, Gram, N);
            --  The caller's array may be smaller: the rest is dropped
            Got := Natural'Min (Size, Data'Length);
            Data (Data'First .. Data'First + Got - 1) := Gram (0 .. Got - 1);
         end;
         Stat := Ok;
      end;
   end Slot_Receive_From;

   function Is_Bound
     (B : Backend_Handle'Class; Slot : Socket_Slot) return Boolean is
     (Usable (B, Slot));

   function State_Of
     (B : Backend_Handle'Class; Slot : Socket_Slot) return Socket_State is
     (if Usable (B, Slot) then B.Slots (Slot).State else Closed);

   function Available_Of
     (B : Backend_Handle'Class; Slot : Socket_Slot) return Natural is
     (if Usable (B, Slot) then B.Slots (Slot).Rx_Ring.Count else 0);

   function Space_Of
     (B : Backend_Handle'Class; Slot : Socket_Slot) return Natural is
     (if Usable (B, Slot)
      then Space (B.Slots (Slot).Tx_Ring, B.Slots (Slot).Tx'Length)
      else 0);
end Keel.Net.Backend;
