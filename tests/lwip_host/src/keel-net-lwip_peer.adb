--  SPDX-License-Identifier: Apache-2.0
with Interfaces.C;
with System;
with Keel.Net.LWIP_State;

package body Keel.Net.LWIP_Peer is
   use Interfaces.C;
   package LS renames Keel.Net.LWIP_State;
   package Link renames Keel.Net.Link;

   type Tx_Fn is access function
     (Ctx : System.Address; Frame : System.Address; Len : unsigned_short)
      return int
     with Convention => C;
   type Rx_Fn is access function
     (Ctx : System.Address; Frame : System.Address; Max_Len : unsigned_short)
      return int
     with Convention => C;

   function C_Open
     (MAC : System.Address; DHCP : int; IP, Mask, GW : System.Address;
      Tx : Tx_Fn; Rx : Rx_Fn; Ctx : System.Address) return int
     with Import, Convention => C, External_Name => "peer_keel_lwip_open";
   procedure C_Close
     with Import, Convention => C, External_Name => "peer_keel_lwip_close";
   function C_Poll (Now_Ms : unsigned; Link_Up : int) return int
     with Import, Convention => C, External_Name => "peer_keel_lwip_poll";
   function C_Link_State return int
     with Import, Convention => C,
       External_Name => "peer_keel_lwip_link_state";
   procedure C_Address (IP : System.Address)
     with Import, Convention => C, External_Name => "peer_keel_lwip_address";
   function C_Acquire (Kind : int) return int
     with Import, Convention => C,
       External_Name => "peer_keel_lwip_slot_acquire";
   procedure C_Release (Slot : int)
     with Import, Convention => C,
       External_Name => "peer_keel_lwip_slot_release";
   function C_Connect (Slot : int; IP : System.Address; Port : unsigned_short)
     return int
     with Import, Convention => C,
       External_Name => "peer_keel_lwip_tcp_connect";
   function C_Listen (Slot : int; Port : unsigned_short) return int
     with Import, Convention => C,
       External_Name => "peer_keel_lwip_tcp_listen";
   function C_Bind (Slot : int; Port : unsigned_short) return int
     with Import, Convention => C, External_Name => "peer_keel_lwip_udp_bind";
   function C_Slot_Close (Slot : int) return int
     with Import, Convention => C,
       External_Name => "peer_keel_lwip_slot_close";
   procedure C_Slot_State (Slot : int; State, Reason : out int)
     with Import, Convention => C,
       External_Name => "peer_keel_lwip_slot_state";
   function C_Pull
     (Slot : int; Buf : System.Address; Len : unsigned_short;
      Got : out unsigned_short) return int
     with Import, Convention => C, External_Name => "peer_keel_lwip_tcp_pull";
   function C_Push
     (Slot : int; Buf : System.Address; Len : unsigned_short;
      Sent : out unsigned_short) return int
     with Import, Convention => C, External_Name => "peer_keel_lwip_tcp_push";
   function C_Pending (Slot : int) return unsigned_short
     with Import, Convention => C,
       External_Name => "peer_keel_lwip_udp_pending";
   function C_UDP_Pull
     (Slot : int; Buf : System.Address; Len : unsigned_short;
      Got : out unsigned_short; From : System.Address;
      Port : out unsigned_short) return int
     with Import, Convention => C, External_Name => "peer_keel_lwip_udp_pull";
   function C_UDP_Push
     (Slot : int; Buf : System.Address; Len : unsigned_short;
      To : System.Address; Port : unsigned_short) return int
     with Import, Convention => C, External_Name => "peer_keel_lwip_udp_push";
   function C_Asserts return unsigned
     with Import, Convention => C, External_Name => "peer_keel_lwip_asserts";
   procedure C_Seed (Value : unsigned)
     with Import, Convention => C, External_Name => "peer_keel_lwip_seed";

   --  The link of the open stack. lwIP has one stack per program, so
   --  there is at most one.
   type Any_Link is access all Link.Link_Handle'Class;
   Active : Any_Link := null;
   Open_Handle : Boolean := False;

   function Link_Tx
     (Ctx : System.Address; Frame : System.Address; Len : unsigned_short)
      return int
     with Convention => C;
   function Link_Rx
     (Ctx : System.Address; Frame : System.Address; Max_Len : unsigned_short)
      return int
     with Convention => C;

   function Link_Tx
     (Ctx : System.Address; Frame : System.Address; Len : unsigned_short)
      return int
   is
      pragma Unreferenced (Ctx);
      N : constant Natural := Natural (Len);
      Stat : Net_Status;
   begin
      if Active = null or else not LS.Is_Valid_Frame_Length (N) then
         return -1;
      end if;
      declare
         Bytes : Byte_Array (1 .. Buffer_Index (N))
           with Import, Address => Frame;
      begin
         Active.Send_Frame (Bytes, Stat);
      end;
      return (if Stat = Ok then 0 else -1);
   end Link_Tx;

   function Link_Rx
     (Ctx : System.Address; Frame : System.Address; Max_Len : unsigned_short)
      return int
   is
      pragma Unreferenced (Ctx);
      Got : Natural;
      Stat : Net_Status;
   begin
      if Active = null or else Natural (Max_Len) < Link.Max_Frame_Length then
         return -1;
      end if;
      declare
         Bytes : Byte_Array (1 .. Link.Max_Frame_Length)
           with Import, Address => Frame;
      begin
         Active.Receive_Frame (Bytes, Got, Stat);
      end;
      if Stat /= Ok then
         return -1;
      elsif Got = 0 then
         return 0;
      elsif not LS.Is_Valid_Frame_Length (Got) then
         --  A runt or oversize frame: drop it, keep polling
         return 0;
      end if;
      return int (Got);
   end Link_Rx;

   function Idx (Slot : Valid_Slot) return int is
     (int (LS.Index_Of_Slot (Slot)));

   procedure Update_Link (N : in out LWIP_Handle) is
      A : Byte_Array (1 .. 4);
   begin
      C_Address (A'Address);
      Set_Link_State
        (N, LS.Link_Of_Code (Integer (C_Link_State)), IPv4_Address (A));
   end Update_Link;

   overriding procedure Open
     (N : in out LWIP_Handle; Config : Settings; Stat : out Net_Status)
   is
      MAC : constant Link.MAC_Address := N.Link.Hardware_Address_Of;
      M : Byte_Array (1 .. 6);
      IP : Byte_Array (1 .. 4) := Byte_Array (Config.Address);
      Mask : Byte_Array (1 .. 4) := Byte_Array (Config.Netmask);
      GW : Byte_Array (1 .. 4) := Byte_Array (Config.Gateway);
      R : int;
   begin
      if Is_Open (N) or else Open_Handle then
         Stat := In_Use;
         return;
      elsif not LS.Is_Valid_Config (Config, MAC) then
         Stat := Invalid_Config;
         return;
      end if;
      for I in 1 .. 6 loop
         M (I) := MAC (I);
      end loop;
      Active := N.Link;
      R := C_Open
        (M'Address, (if Config.Mode = DHCP then 1 else 0),
         IP'Address, Mask'Address, GW'Address,
         Link_Tx'Access, Link_Rx'Access, System.Null_Address);
      if R /= 0 then
         Active := null;
         Stat := LS.Map_Shim_Code (Integer (R));
         return;
      end if;
      N.DHCP := Config.Mode = DHCP;
      Open_Handle := True;
      Mark_Open (N, Config);
      Update_Link (N);
      Stat := Ok;
   end Open;

   overriding procedure Close
     (N : in out LWIP_Handle; Stat : out Net_Status) is
   begin
      if not Is_Open (N) then
         Stat := Not_Open;
         return;
      end if;
      C_Close;
      Active := null;
      Open_Handle := False;
      Mark_Closed (N);
      Stat := Ok;
   end Close;

   overriding procedure Poll
     (N : in out LWIP_Handle; Now : Keel.Time.Time; Stat : out Net_Status)
   is
      R : int;
   begin
      if not Is_Open (N) then
         Stat := Not_Open;
         return;
      end if;
      R := C_Poll
        (unsigned (LS.Milliseconds_Of (Now)),
         (if N.Link.Is_Up then 1 else 0));
      Update_Link (N);
      Service (N);
      Stat := LS.Map_Shim_Code (Integer (R));
   end Poll;

   function Assert_Count return Interfaces.Unsigned_32 is
     (Interfaces.Unsigned_32 (C_Asserts));

   procedure Seed (Value : Interfaces.Unsigned_32) is
   begin
      C_Seed (unsigned (Value));
   end Seed;

   overriding procedure Acquire_Slot
     (B : in out LWIP_Handle; Kind : Transport;
      Slot : out Socket_Slot; Stat : out Net_Status)
   is
      R : int;
   begin
      if not Is_Open (B) then
         Slot := No_Slot;
         Stat := Not_Open;
         return;
      end if;
      R := C_Acquire (if Kind = TCP then 0 else 1);
      if R < 0 then
         Slot := No_Slot;
         Stat := No_Resources;
      else
         Slot := LS.Slot_Of_Index (Integer (R));
         Stat := (if Slot = No_Slot then No_Resources else Ok);
      end if;
   end Acquire_Slot;

   overriding procedure Release_Slot
     (B : in out LWIP_Handle; Slot : Valid_Slot; Stat : out Net_Status) is
   begin
      if not Is_Open (B) then
         Stat := Not_Open;
         return;
      end if;
      C_Release (Idx (Slot));
      Stat := Ok;
   end Release_Slot;

   overriding procedure Start_Connect
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      To : IPv4_Address; Port : Port_Number; Stat : out Net_Status)
   is
      A : Byte_Array (1 .. 4) := Byte_Array (To);
   begin
      if not Is_Open (B) then
         Stat := Not_Open;
         return;
      end if;
      Stat := LS.Map_Shim_Code
        (Integer (C_Connect (Idx (Slot), A'Address, unsigned_short (Port))));
   end Start_Connect;

   overriding procedure Start_Listen
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status) is
   begin
      if not Is_Open (B) then
         Stat := Not_Open;
         return;
      end if;
      Stat := LS.Map_Shim_Code
        (Integer (C_Listen (Idx (Slot), unsigned_short (Port))));
   end Start_Listen;

   overriding procedure Bind_UDP
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status) is
   begin
      if not Is_Open (B) then
         Stat := Not_Open;
         return;
      end if;
      Stat := LS.Map_Shim_Code
        (Integer (C_Bind (Idx (Slot), unsigned_short (Port))));
   end Bind_UDP;

   overriding procedure Start_Close
     (B : in out LWIP_Handle; Slot : Valid_Slot; Stat : out Net_Status) is
   begin
      if not Is_Open (B) then
         Stat := Not_Open;
         return;
      end if;
      Stat := LS.Map_Shim_Code
        (Integer (C_Slot_Close (Idx (Slot))));
   end Start_Close;

   overriding procedure Slot_State
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      State : out Socket_State; Reason : out Net_Status)
   is
      S, R : int;
   begin
      if not Is_Open (B) then
         State := Closed;
         Reason := Ok;
         return;
      end if;
      C_Slot_State (Idx (Slot), S, R);
      State := LS.State_Of_Code (Integer (S));
      Reason := LS.Reason_Of_Code (Integer (R));
   end Slot_State;

   overriding procedure Pull
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural; Stat : out Net_Status)
   is
      G : unsigned_short := 0;
      Len : constant Natural := Natural'Min (Into'Length, 65_535);
      R : int;
   begin
      Into := [others => 0];
      Got := 0;
      if not Is_Open (B) then
         Stat := Not_Open;
         return;
      elsif Len = 0 then
         Stat := Ok;
         return;
      end if;
      R := C_Pull (Idx (Slot), Into'Address, unsigned_short (Len), G);
      Stat := LS.Map_Shim_Code (Integer (R));
      if Stat = Ok then
         Got := Natural'Min (Natural (G), Len);
      end if;
   end Pull;

   overriding procedure Push
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      From : Byte_Array; Sent : out Natural; Stat : out Net_Status)
   is
      S : unsigned_short := 0;
      Len : constant Natural := Natural'Min (From'Length, 65_535);
      R : int;
   begin
      Sent := 0;
      if not Is_Open (B) then
         Stat := Not_Open;
         return;
      elsif Len = 0 then
         Stat := Ok;
         return;
      end if;
      R := C_Push (Idx (Slot), From'Address, unsigned_short (Len), S);
      Stat := LS.Map_Shim_Code (Integer (R));
      if Stat = Ok then
         Sent := Natural'Min (Natural (S), Len);
      end if;
   end Push;

   overriding procedure Pending_Datagram
     (B : in out LWIP_Handle; Slot : Valid_Slot; Size : out Natural) is
   begin
      if not Is_Open (B) then
         Size := 0;
         return;
      end if;
      Size := Natural (C_Pending (Idx (Slot)));
   end Pending_Datagram;

   overriding procedure Pull_Datagram
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural;
      From : out IPv4_Address; Port : out Port_Number;
      Stat : out Net_Status)
   is
      G : unsigned_short := 0;
      P : unsigned_short := 0;
      A : Byte_Array (1 .. 4) := [others => 0];
      Len : constant Natural := Natural'Min (Into'Length, 65_535);
      R : int;
   begin
      Into := [others => 0];
      Got := 0;
      From := Any_Address;
      Port := 0;
      if not Is_Open (B) then
         Stat := Not_Open;
         return;
      end if;
      --  A zero-length datagram still needs a buffer address
      declare
         Sink : Byte_Array (1 .. Natural'Max (Len, 1)) := [others => 0];
      begin
         R := C_UDP_Pull
           (Idx (Slot), Sink'Address, unsigned_short (Len), G, A'Address, P);
         if Len > 0 then
            Into (Into'First .. Into'First + Len - 1) := Sink (1 .. Len);
         end if;
      end;
      Stat := LS.Map_Shim_Code (Integer (R));
      if Stat = Ok then
         Got := Natural'Min (Natural (G), Len);
         From := IPv4_Address (A);
         Port := Port_Number (P);
      end if;
   end Pull_Datagram;

   overriding procedure Push_Datagram
     (B : in out LWIP_Handle; Slot : Valid_Slot;
      Data : Byte_Array; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status)
   is
      A : Byte_Array (1 .. 4) := Byte_Array (To);
      R : int;
   begin
      if not Is_Open (B) then
         Stat := Not_Open;
         return;
      elsif Data'Length > 65_507 then
         Stat := Protocol_Error;
         return;
      end if;
      declare
         Buf : Byte_Array (1 .. Natural'Max (Data'Length, 1)) := [others => 0];
      begin
         if Data'Length > 0 then
            Buf (1 .. Data'Length) := Data;
         end if;
         R := C_UDP_Push
           (Idx (Slot), Buf'Address, unsigned_short (Data'Length),
            A'Address, unsigned_short (Port));
      end;
      Stat := LS.Map_Shim_Code (Integer (R));
   end Push_Datagram;
end Keel.Net.LWIP_Peer;
