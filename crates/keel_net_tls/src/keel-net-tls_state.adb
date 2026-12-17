--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.TLS_State
  with SPARK_Mode
is
   function Is_Valid_Hostname (Host : String) return Boolean is
   begin
      if Host'Length = 0 or else Host'Length > Max_Hostname_Length then
         return False;
      end if;
      for C of Host loop
         if Character'Pos (C) < 33 or else Character'Pos (C) > 126 then
            return False;
         end if;
      end loop;
      return True;
   end Is_Valid_Hostname;

   function Is_Valid_Open_Config
     (Host            : String;
      Verify          : Verify_Mode;
      CA_Cert_Length  : Natural;
      Has_Entropy     : Boolean;
      Client_Cert_Len : Natural;
      Client_Key_Len  : Natural) return Boolean
   is
      Client_Pair_Ok : constant Boolean :=
        (Client_Cert_Len = 0 and then Client_Key_Len = 0)
        or else (Client_Cert_Len > 0 and then Client_Key_Len > 0);
   begin
      if not Has_Entropy or else not Client_Pair_Ok then
         return False;
      end if;
      if Verify = Verify_Required then
         if CA_Cert_Length = 0 or else not Is_Valid_Hostname (Host) then
            return False;
         end if;
      else
         if Host'Length > 0 and then not Is_Valid_Hostname (Host) then
            return False;
         end if;
      end if;
      return True;
   end Is_Valid_Open_Config;

   function Map_Shim_Code (Code : Integer) return Net_Status is
   begin
      case Code is
         when Shim_Ok =>
            return Ok;
         when Shim_Want_Read | Shim_Want_Write =>
            return Would_Block;
         when Shim_Eof =>
            return Connection_Closed;
         when Shim_No_Slot | Shim_No_Mem | Shim_No_Pool =>
            return No_Resources;
         when Shim_Bad_Arg | Shim_Bad_Cert =>
            return Invalid_Config;
         when Shim_Not_Open =>
            return Not_Open;
         when Shim_Verify_Fail | Shim_Handshake =>
            return Security_Error;
         when Shim_Conn_Reset =>
            return Connection_Reset;
         when others =>
            return Io_Error;
      end case;
   end Map_Shim_Code;

   procedure Transition_Open
     (State     : in out TLS_State;
      Shim_Code : Integer;
      Stat      : out Net_Status)
   is
   begin
      if Shim_Code = Shim_Ok then
         State := Handshaking;
         Stat := Ok;
      else
         State := Closed;
         Stat := Map_Shim_Code (Shim_Code);
         if Stat = Ok then
            Stat := Io_Error;
         end if;
      end if;
   end Transition_Open;

   procedure Transition_Handshake
     (State     : in out TLS_State;
      Shim_Code : Integer;
      Stat      : out Net_Status)
   is
   begin
      if Shim_Code = Shim_Ok then
         State := Connected;
         Stat := Ok;
      elsif Shim_Code = Shim_Want_Read or else Shim_Code = Shim_Want_Write then
         State := Handshaking;
         Stat := Would_Block;
      else
         State := Failed;
         Stat := Map_Shim_Code (Shim_Code);
         if Stat = Ok or else Stat = Would_Block then
            Stat := Security_Error;
         end if;
      end if;
   end Transition_Handshake;

   procedure Transition_Read
     (State     : in out TLS_State;
      Shim_Code : Integer;
      Requested : Natural;
      Raw_Got   : Natural;
      Got       : out Natural;
      Stat      : out Net_Status)
   is
   begin
      if Shim_Code = Shim_Ok then
         if Raw_Got <= Requested then
            Got := Raw_Got;
            Stat := Ok;
         else
            Got := 0;
            State := Failed;
            Stat := Protocol_Error;
         end if;
      elsif Shim_Code = Shim_Want_Read or else Shim_Code = Shim_Want_Write then
         Got := 0;
         Stat := Would_Block;
      else
         Got := 0;
         State := Failed;
         Stat := Map_Shim_Code (Shim_Code);
         if Stat = Ok or else Stat = Would_Block then
            Stat := Io_Error;
         end if;
      end if;
   end Transition_Read;

   procedure Transition_Write
     (State     : in out TLS_State;
      Shim_Code : Integer;
      Requested : Natural;
      Raw_Sent  : Natural;
      Sent      : out Natural;
      Stat      : out Net_Status)
   is
   begin
      if Shim_Code = Shim_Ok then
         if Raw_Sent <= Requested then
            Sent := Raw_Sent;
            Stat := Ok;
         else
            Sent := 0;
            State := Failed;
            Stat := Protocol_Error;
         end if;
      elsif Shim_Code = Shim_Want_Read or else Shim_Code = Shim_Want_Write then
         Sent := 0;
         Stat := Would_Block;
      else
         Sent := 0;
         State := Failed;
         Stat := Map_Shim_Code (Shim_Code);
         if Stat = Ok or else Stat = Would_Block then
            Stat := Io_Error;
         end if;
      end if;
   end Transition_Write;

   procedure Transition_Close (State : out TLS_State) is
   begin
      State := Closed;
   end Transition_Close;
end Keel.Net.TLS_State;
