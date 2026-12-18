--  SPDX-License-Identifier: Apache-2.0
package body Virtual_Wire is

   type Frame_Buffer is record
      Len  : Natural := 0;
      Data : Byte_Array (1 .. Max_Frame_Length) := [others => 0];
   end record;
   type Frame_Array is array (1 .. Queue_Depth) of Frame_Buffer;

   type Queue is record
      Items : Frame_Array;
      Head  : Natural := 1;
      Count : Natural := 0;
   end record;

   type Queue_Array is array (Port_Id) of Queue;
   type Bool_Array is array (Port_Id) of Boolean;
   type MAC_Array is array (Port_Id) of MAC_Address;
   type Count_Array is array (Port_Id) of Natural;

   --  Frames waiting to be received on each port
   Inbox   : Queue_Array;
   Held    : Queue_Array;
   Holding : Boolean := False;
   Up      : Bool_Array := [others => True];
   MACs    : MAC_Array := [[16#02#, 0, 0, 0, 0, 16#0A#],
                           [16#02#, 0, 0, 0, 0, 16#0B#]];
   Sent    : Count_Array := [others => 0];
   ARP_Sent, IP_Sent : Count_Array := [others => 0];
   Drop_N  : Natural := 0;
   Dropped : Natural := 0;
   Seq     : Natural := 0;

   function Other (P : Port_Id) return Port_Id is
     (if P = Port_A then Port_B else Port_A);

   procedure Push (Q : in out Queue; F : Frame_Buffer) is
   begin
      if Q.Count < Queue_Depth then
         Q.Items ((Q.Head + Q.Count - 1) mod Queue_Depth + 1) := F;
         Q.Count := Q.Count + 1;
      else
         Dropped := Dropped + 1;
      end if;
   end Push;

   procedure Reset is
   begin
      Inbox := [others => <>];
      Held := [others => <>];
      Holding := False;
      Up := [others => True];
      Sent := [others => 0];
      ARP_Sent := [others => 0];
      IP_Sent := [others => 0];
      Drop_N := 0;
      Dropped := 0;
      Seq := 0;
   end Reset;

   procedure Set_Up (P : Port_Id; Up : Boolean) is
   begin
      Virtual_Wire.Up (P) := Up;
   end Set_Up;

   procedure Set_MAC (P : Port_Id; MAC : MAC_Address) is
   begin
      MACs (P) := MAC;
   end Set_MAC;

   procedure Drop_Every (N : Natural) is
   begin
      Drop_N := N;
   end Drop_Every;

   procedure Hold (On : Boolean) is
   begin
      Holding := On;
   end Hold;

   procedure Release_Held is
   begin
      for P in Port_Id loop
         while Held (P).Count > 0 loop
            Push (Inbox (P), Held (P).Items (Held (P).Head));
            Held (P).Head := Held (P).Head mod Queue_Depth + 1;
            Held (P).Count := Held (P).Count - 1;
         end loop;
      end loop;
   end Release_Held;

   function Sent_Count (P : Port_Id) return Natural is (Sent (P));
   function Dropped_Count return Natural is (Dropped);

   function Sent_Of_Type (P : Port_Id; Ether_Type : Natural) return Natural is
     (if Ether_Type = 16#0806# then ARP_Sent (P)
      elsif Ether_Type = 16#0800# then IP_Sent (P)
      else 0);

   overriding procedure Send_Frame
     (L : in out Wire_Port; Frame : Byte_Array; Stat : out Net_Status)
   is
      F : Frame_Buffer;
      D : constant Port_Id := Other (L.Id);
   begin
      if not Up (L.Id) then
         Stat := Not_Ready;
         return;
      end if;
      Sent (L.Id) := Sent (L.Id) + 1;
      if Frame'Length >= 14 then
         declare
            T : constant Natural :=
              Natural (Frame (Frame'First + 12)) * 256
              + Natural (Frame (Frame'First + 13));
         begin
            if T = 16#0806# then
               ARP_Sent (L.Id) := ARP_Sent (L.Id) + 1;
            elsif T = 16#0800# then
               IP_Sent (L.Id) := IP_Sent (L.Id) + 1;
            end if;
         end;
      end if;
      Seq := Seq + 1;
      if Drop_N > 0 and then Seq mod Drop_N = 0 then
         Dropped := Dropped + 1;
         Stat := Ok;
         return;
      end if;
      if not Up (D) then
         --  The other end is unplugged: the frame is lost
         Stat := Ok;
         return;
      end if;
      F.Len := Frame'Length;
      F.Data (1 .. Frame'Length) := Frame;
      if Holding then
         Push (Held (D), F);
      else
         Push (Inbox (D), F);
      end if;
      Stat := Ok;
   end Send_Frame;

   overriding procedure Receive_Frame
     (L : in out Wire_Port; Frame : out Byte_Array; Got : out Natural;
      Stat : out Net_Status)
   is
      Q : Queue renames Inbox (L.Id);
   begin
      Frame := [others => 0];
      Got := 0;
      Stat := Ok;
      if Q.Count = 0 then
         return;
      end if;
      declare
         F : Frame_Buffer renames Q.Items (Q.Head);
      begin
         Q.Head := Q.Head mod Queue_Depth + 1;
         Q.Count := Q.Count - 1;
         if F.Len > Frame'Length then
            Stat := Io_Error;
            return;
         end if;
         Frame (Frame'First .. Frame'First + F.Len - 1) := F.Data (1 .. F.Len);
         Got := F.Len;
      end;
   end Receive_Frame;

   overriding function Hardware_Address_Of (L : Wire_Port)
     return MAC_Address is
     (MACs (L.Id));

   overriding function Is_Up (L : Wire_Port) return Boolean is (Up (L.Id));
end Virtual_Wire;
