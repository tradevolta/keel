--  SPDX-License-Identifier: Apache-2.0
package body Keel.Telephony.Fake_Transport is
   subtype Index is Positive range 1 .. Capacity;
   type Byte_Queue is record
      Data  : String (Index);
      First : Index := 1;
      Count : Natural range 0 .. Capacity := 0;
   end record;
   In_Queue, Out_Queue : Byte_Queue := (Data => [others => ' '], others => <>);
   Opened : Boolean := False;
   Read_Chunk, Write_Chunk : Positive := Capacity;
   Read_Status, Write_Status : Keel.Telephony.Status := Keel.Telephony.Ok;
   Dropped : Natural := 0;

   function Next (I : Index) return Index is
     (if I = Capacity then 1 else I + 1);

   procedure Push
     (Q : in out Byte_Queue; C : Character; Dropped_Count : out Natural)
   is
      Last : Index;
   begin
      if Q.Count = Capacity then
         Dropped_Count := 1;
      else
         Dropped_Count := 0;
         Last := (Q.First - 1 + Q.Count) mod Capacity + 1;
         Q.Data (Last) := C;
         Q.Count := Q.Count + 1;
      end if;
   end Push;

   procedure Take
     (Q : in out Byte_Queue; C : out Character; Got : out Boolean)
   is
   begin
      Got := Q.Count > 0;
      C := ' ';
      if Got then
         C := Q.Data (Q.First);
         Q.First := Next (Q.First);
         Q.Count := Q.Count - 1;
      end if;
   end Take;

   procedure Open is
   begin
      Opened := True;
   end Open;

   procedure Close is
   begin
      Opened := False;
   end Close;

   procedure Reset is
   begin
      In_Queue := (Data => [others => ' '], others => <>);
      Out_Queue := (Data => [others => ' '], others => <>);
      Opened := False;
      Read_Chunk := Capacity;
      Write_Chunk := Capacity;
      Read_Status := Keel.Telephony.Ok;
      Write_Status := Keel.Telephony.Ok;
      Dropped := 0;
   end Reset;

   function Is_Open return Boolean is
     (Opened);

   procedure Read
     (Text : out String; Last : out Natural;
      Stat : out Keel.Telephony.Status)
   is
      C : Character;
      Got : Boolean;
   begin
      Last := 0;
      if not Opened then
         Stat := Keel.Telephony.Not_Open;
         return;
      end if;
      if Read_Status /= Keel.Telephony.Ok then
         Stat := Read_Status;
         return;
      end if;
      while Last < Text'Length and then Last < Read_Chunk loop
         Take (In_Queue, C, Got);
         exit when not Got;
         Last := Last + 1;
         Text (Text'First + Last - 1) := C;
      end loop;
      Stat := (if Last = 0 then Keel.Telephony.Would_Block else Keel.Telephony.Ok);
   end Read;

   procedure Write
     (Text : String; Sent : out Natural; Stat : out Keel.Telephony.Status)
   is
      D : Natural;
   begin
      Sent := 0;
      if not Opened then
         Stat := Keel.Telephony.Not_Open;
         return;
      end if;
      if Write_Status /= Keel.Telephony.Ok then
         Stat := Write_Status;
         return;
      end if;
      while Sent < Text'Length and then Sent < Write_Chunk loop
         Push (Out_Queue, Text (Text'First + Sent), D);
         if D > 0 then
            Dropped := Dropped + 1;
            Stat := Keel.Telephony.Overflow;
            return;
         end if;
         Sent := Sent + 1;
      end loop;
      Stat := (if Sent = 0 then Keel.Telephony.Would_Block else Keel.Telephony.Ok);
   end Write;

   procedure Peer_Send (Text : String) is
      D : Natural;
   begin
      for C of Text loop
         Push (In_Queue, C, D);
         Dropped := Dropped + D;
      end loop;
   end Peer_Send;

   procedure Peer_Take (Text : out String; Last : out Natural) is
      C : Character;
      Got : Boolean;
   begin
      Last := 0;
      while Last < Text'Length loop
         Take (Out_Queue, C, Got);
         exit when not Got;
         Last := Last + 1;
         Text (Text'First + Last - 1) := C;
      end loop;
   end Peer_Take;

   function Peer_Pending_Of return Natural is
     (In_Queue.Count);
   function Device_Pending_Of return Natural is
     (Out_Queue.Count);
   function Dropped_Of return Natural is
     (Dropped);

   procedure Set_Read_Chunk (Chunk : Positive) is
   begin
      Read_Chunk := Chunk;
   end Set_Read_Chunk;
   procedure Set_Write_Chunk (Chunk : Positive) is
   begin
      Write_Chunk := Chunk;
   end Set_Write_Chunk;
   procedure Set_Read_Status (Stat : Keel.Telephony.Status) is
   begin
      Read_Status := Stat;
   end Set_Read_Status;
   procedure Set_Write_Status (Stat : Keel.Telephony.Status) is
   begin
      Write_Status := Stat;
   end Set_Write_Status;
end Keel.Telephony.Fake_Transport;
