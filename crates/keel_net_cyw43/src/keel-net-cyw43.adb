--  SPDX-License-Identifier: Apache-2.0
with Interfaces.C;
with System;
with Keel.Time.Bare;
with Keel.Net.CYW43_Frames;
with RP2350_SVD.ROSC;

package body Keel.Net.CYW43 is
   use Interfaces.C;
   package F renames Keel.Net.CYW43_Frames;

   function C_Open return int
     with Import, Convention => C, External_Name => "keel_cyw43_open";
   procedure C_Close
     with Import, Convention => C, External_Name => "keel_cyw43_close";
   function C_Join
     (SSID : System.Address; SSID_Len : size_t;
      Key : System.Address; Key_Len : size_t; Auth : int) return int
     with Import, Convention => C, External_Name => "keel_cyw43_join";
   function C_Leave return int
     with Import, Convention => C, External_Name => "keel_cyw43_leave";
   procedure C_Service
     with Import, Convention => C, External_Name => "keel_cyw43_service";
   function C_Is_Up return int
     with Import, Convention => C, External_Name => "keel_cyw43_is_up";
   function C_Join_Failed return int
     with Import, Convention => C, External_Name => "keel_cyw43_join_failed";
   procedure C_MAC (MAC : System.Address)
     with Import, Convention => C, External_Name => "keel_cyw43_mac";
   function C_Send (Frame : System.Address; Len : size_t) return int
     with Import, Convention => C, External_Name => "keel_cyw43_send";
   function C_Recv (Frame : System.Address; Max_Len : size_t) return int
     with Import, Convention => C, External_Name => "keel_cyw43_recv";

   function Ticks_Us return unsigned
     with Export, Convention => C, External_Name => "keel_cyw43_ticks_us";
   function Board_Id return unsigned
     with Export, Convention => C, External_Name => "keel_cyw43_board_id";

   function Ticks_Us return unsigned is
   begin
      if Keel.Time.Bare.Is_Started then
         return unsigned
           (Long_Long_Integer (Keel.Time.Bare.Clock) mod 2**32);
      end if;
      return 0;
   end Ticks_Us;

   function Board_Id return unsigned is
      Acc : unsigned := 16#4B45_454C#;
   begin
      for I in 1 .. 32 loop
         Acc := Acc * 2
           + (if RP2350_SVD.ROSC.ROSC_Periph.RANDOMBIT.RANDOMBIT
              then 1 else 0);
      end loop;
      return Acc;
   end Board_Id;

   procedure Open (L : in out CYW43_Handle; Stat : out Net_Status) is
      R : int;
      M : Byte_Array (1 .. 6);
   begin
      if L.Opened then
         Stat := In_Use;
         return;
      end if;
      R := C_Open;
      if R /= 0 then
         Stat := (if R = -4 then In_Use else Io_Error);
         return;
      end if;
      C_MAC (M'Address);
      for I in 1 .. 6 loop
         L.MAC (I) := M (I);
      end loop;
      if L.MAC = No_MAC then
         C_Close;
         Stat := Io_Error;
         return;
      end if;
      L.Opened := True;
      L.Joining := False;
      L.Failed := False;
      Stat := Ok;
   end Open;

   procedure Close (L : in out CYW43_Handle; Stat : out Net_Status) is
   begin
      if not L.Opened then
         Stat := Not_Open;
         return;
      end if;
      C_Close;
      L.Opened := False;
      L.Joining := False;
      Stat := Ok;
   end Close;

   procedure Join
     (L    : in out CYW43_Handle;
      SSID : String;
      Key  : String;
      Stat : out Net_Status;
      Auth : Auth_Mode := WPA2_PSK)
   is
      S : Byte_Array (1 .. SSID'Length);
      K : Byte_Array (1 .. Natural'Max (Key'Length, 1));
      R : int;
   begin
      if not L.Opened then
         Stat := Not_Open;
         return;
      elsif not F.Is_Valid_SSID (SSID)
        or else (Auth = WPA2_PSK and then not F.Is_Valid_Key (Key))
        or else (Auth = Open_Network and then Key'Length /= 0)
      then
         Stat := Invalid_Config;
         return;
      end if;
      for I in SSID'Range loop
         S (I - SSID'First + 1) := Character'Pos (SSID (I));
      end loop;
      if Key'Length > 0 then
         for I in Key'Range loop
            K (I - Key'First + 1) := Character'Pos (Key (I));
         end loop;
      end if;
      R := C_Join
        (S'Address, S'Length,
         (if Key'Length = 0 then System.Null_Address else K'Address),
         Key'Length,
         (if Auth = Open_Network then 0 else 1));
      if R /= 0 then
         Stat := (if R = -2 then Invalid_Config else Io_Error);
         return;
      end if;
      L.Joining := True;
      L.Failed := False;
      Stat := Ok;
   end Join;

   procedure Leave (L : in out CYW43_Handle; Stat : out Net_Status) is
   begin
      if not L.Opened then
         Stat := Not_Open;
         return;
      end if;
      Stat := (if C_Leave = 0 then Ok else Io_Error);
      L.Joining := False;
   end Leave;

   procedure Service (L : in out CYW43_Handle; Stat : out Net_Status) is
   begin
      if not L.Opened then
         Stat := Not_Open;
         return;
      end if;
      C_Service;
      L.Failed := C_Join_Failed /= 0;
      if L.Failed then
         L.Joining := False;
      end if;
      Stat := Ok;
   end Service;

   function Join_Failed (L : CYW43_Handle) return Boolean is (L.Failed);

   overriding procedure Send_Frame
     (L : in out CYW43_Handle; Frame : Byte_Array; Stat : out Net_Status)
   is
      R : int;
   begin
      if not L.Opened then
         Stat := Not_Open;
         return;
      elsif not Is_Up (L) then
         Stat := Not_Ready;
         return;
      elsif not F.Is_Valid_Frame_Length (Frame'Length) then
         Stat := Invalid_Config;
         return;
      end if;
      C_Service;
      R := C_Send (Frame'Address, Frame'Length);
      Stat := (if R = 0 then Ok else Io_Error);
   end Send_Frame;

   overriding procedure Receive_Frame
     (L : in out CYW43_Handle; Frame : out Byte_Array; Got : out Natural;
      Stat : out Net_Status)
   is
      Buf : Byte_Array (1 .. Max_Frame_Length) := [others => 0];
      N : int;
   begin
      Got := 0;
      Frame := [others => 0];
      if not L.Opened then
         Stat := Not_Open;
         return;
      end if;
      N := C_Recv (Buf'Address, Max_Frame_Length);
      if N <= 0 then
         Stat := Ok;
         return;
      elsif Natural (N) > Frame'Length then
         Stat := Io_Error;
         return;
      end if;
      Frame (Frame'First .. Frame'First + Natural (N) - 1) :=
        Buf (1 .. Natural (N));
      Got := Natural (N);
      Stat := Ok;
   end Receive_Frame;

   overriding function Hardware_Address_Of
     (L : CYW43_Handle) return MAC_Address is (L.MAC);

   overriding function Is_Up (L : CYW43_Handle) return Boolean is
     (L.Opened and then C_Is_Up /= 0);
end Keel.Net.CYW43;
