--  SPDX-License-Identifier: Apache-2.0
with Interfaces.C;
with System;
with System.Address_To_Access_Conversions;

package body Keel.Net.TLS is
   use Interfaces;
   use Interfaces.C;
   package TS renames Keel.Net.TLS_State;
   use type TS.TLS_State;

   type C_Send_Fn is access function
     (Ctx : System.Address;
      Buf : System.Address;
      Len : size_t) return int
     with Convention => C;

   type C_Recv_Fn is access function
     (Ctx : System.Address;
      Buf : System.Address;
      Len : size_t) return int
     with Convention => C;

   type C_Entropy_Fn is access function
     (Ctx     : System.Address;
      Out_Buf : System.Address;
      Len     : size_t) return int
     with Convention => C;

   type C_Clock_Fn is access function
     (Ctx : System.Address) return Integer_64
     with Convention => C;

   function C_Pool_Init
     (Pool_Buf : System.Address; Pool_Len : size_t) return int
     with Import, Convention => C, External_Name => "keel_tls_pool_init";

   procedure C_Pool_Usage
     (Cur_Used : out size_t; Max_Used : out size_t)
     with Import, Convention => C, External_Name => "keel_tls_pool_usage";

   function C_Open
     (Out_Slot        : out int;
      Send_Fn         : C_Send_Fn;
      Recv_Fn         : C_Recv_Fn;
      Bio_Ctx         : System.Address;
      Entropy_Fn      : C_Entropy_Fn;
      Entropy_Ctx     : System.Address;
      Clock_Fn        : C_Clock_Fn;
      Clock_Ctx       : System.Address;
      Hostname        : System.Address;
      Hostname_Len    : size_t;
      CA_Cert         : System.Address;
      CA_Cert_Len     : size_t;
      Client_Cert     : System.Address;
      Client_Cert_Len : size_t;
      Client_Key      : System.Address;
      Client_Key_Len  : size_t;
      Verify_Mode_Val : int;
      Use_SE          : int;
      Secure_Slot     : int;
      Out_Mbedtls_Err : out int) return int
     with Import, Convention => C, External_Name => "keel_tls_open";

   function C_Handshake
     (Slot             : int;
      Out_Verify_Flags : out Unsigned_32;
      Out_Mbedtls_Err  : out int) return int
     with Import, Convention => C, External_Name => "keel_tls_handshake";

   function C_Read
     (Slot            : int;
      Buf             : System.Address;
      Len             : size_t;
      Out_Got         : out size_t;
      Out_Mbedtls_Err : out int) return int
     with Import, Convention => C, External_Name => "keel_tls_read";

   function C_Write
     (Slot            : int;
      Buf             : System.Address;
      Len             : size_t;
      Out_Sent        : out size_t;
      Out_Mbedtls_Err : out int) return int
     with Import, Convention => C, External_Name => "keel_tls_write";

   function C_Avail (Slot : int) return size_t
     with Import, Convention => C, External_Name => "keel_tls_avail";

   procedure C_Close (Slot : int)
     with Import, Convention => C, External_Name => "keel_tls_close";

   --  Per-slot Ada callback contexts (no heap, indexed 0 .. Max_Sessions - 1)
   type Stream_Access is access all Stream.Stream_Handle'Class;

   type Slot_Context is record
      Transport : Stream_Access  := null;
      Entropy   : Entropy_Source := null;
      Clock     : Clock_Source   := null;
   end record;

   subtype C_Slot_Index is Integer range 0 .. TS.Max_Sessions - 1;
   Slot_Contexts : array (C_Slot_Index) of Slot_Context;

   package Slot_Ctx_Conv is new
     System.Address_To_Access_Conversions (Slot_Context);
   use type Slot_Ctx_Conv.Object_Pointer;

   Max_Cert_Staging : constant := 8_192;

   function Is_PEM (Data : Byte_Array) return Boolean is
      Prefix : constant String := "-----BEGIN ";
   begin
      if Data'Length < Prefix'Length then
         return False;
      end if;
      for I in Prefix'Range loop
         if Data (Data'First + (I - Prefix'First)) /=
           Character'Pos (Prefix (I))
         then
            return False;
         end if;
      end loop;
      return True;
   end Is_PEM;

   function Bio_Send_Cb
     (Ctx : System.Address;
      Buf : System.Address;
      Len : size_t) return int
     with Convention => C;

   function Bio_Recv_Cb
     (Ctx : System.Address;
      Buf : System.Address;
      Len : size_t) return int
     with Convention => C;

   function Entropy_Cb
     (Ctx     : System.Address;
      Out_Buf : System.Address;
      Len     : size_t) return int
     with Convention => C;

   function Clock_Cb (Ctx : System.Address) return Integer_64
     with Convention => C;

   function Bio_Send_Cb
     (Ctx : System.Address;
      Buf : System.Address;
      Len : size_t) return int
   is
      SC   : constant Slot_Ctx_Conv.Object_Pointer :=
        Slot_Ctx_Conv.To_Pointer (Ctx);
      N    : constant Natural := Natural (Len);
      Sent : Natural := 0;
      Stat : Net_Status;
   begin
      if SC = null or else SC.Transport = null then
         return -3;
      end if;
      if N = 0 then
         return 0;
      end if;
      declare
         Bytes : Byte_Array (1 .. N) with Import, Address => Buf;
      begin
         SC.Transport.Write (Bytes, Sent, Stat);
      end;
      if Stat = Ok then
         return int (Sent);
      elsif Stat = Would_Block then
         return -1;
      elsif Stat = Connection_Reset or else Stat = Connection_Closed then
         return -2;
      else
         return -3;
      end if;
   end Bio_Send_Cb;

   function Bio_Recv_Cb
     (Ctx : System.Address;
      Buf : System.Address;
      Len : size_t) return int
   is
      SC   : constant Slot_Ctx_Conv.Object_Pointer :=
        Slot_Ctx_Conv.To_Pointer (Ctx);
      N    : constant Natural := Natural (Len);
      Got  : Natural := 0;
      Stat : Net_Status;
   begin
      if SC = null or else SC.Transport = null then
         return -3;
      end if;
      if N = 0 then
         return 0;
      end if;
      declare
         Bytes : Byte_Array (1 .. N) with Import, Address => Buf;
      begin
         SC.Transport.Read (Bytes, Got, Stat);
      end;
      if Stat = Ok then
         return int (Got);
      elsif Stat = Connection_Closed then
         return 0;
      elsif Stat = Would_Block then
         return -1;
      elsif Stat = Connection_Reset then
         return -2;
      else
         return -3;
      end if;
   end Bio_Recv_Cb;

   function Entropy_Cb
     (Ctx     : System.Address;
      Out_Buf : System.Address;
      Len     : size_t) return int
   is
      SC   : constant Slot_Ctx_Conv.Object_Pointer :=
        Slot_Ctx_Conv.To_Pointer (Ctx);
      N    : constant Natural := Natural (Len);
      Stat : Net_Status := Io_Error;
   begin
      if SC = null or else SC.Entropy = null then
         return -1;
      end if;
      if N = 0 then
         return 0;
      end if;
      declare
         Bytes : Byte_Array (1 .. N) with Import, Address => Out_Buf;
      begin
         SC.Entropy (Bytes, Stat);
      end;
      return (if Stat = Ok then 0 else -1);
   end Entropy_Cb;

   function Clock_Cb (Ctx : System.Address) return Integer_64 is
      SC : constant Slot_Ctx_Conv.Object_Pointer :=
        Slot_Ctx_Conv.To_Pointer (Ctx);
   begin
      if SC = null or else SC.Clock = null then
         return 0;
      end if;
      return SC.Clock.all;
   end Clock_Cb;

   procedure Init_Pool
     (Buffer : not null access Byte_Array; Stat : out Net_Status)
   is
      R : int;
   begin
      if Buffer'Length = 0 then
         Stat := Invalid_Config;
         return;
      end if;
      R := C_Pool_Init (Buffer (Buffer'First)'Address, size_t (Buffer'Length));
      Stat := TS.Map_Shim_Code (Integer (R));
   end Init_Pool;

   procedure Pool_Usage
     (Current_Bytes : out Natural; Peak_Bytes : out Natural)
   is
      Cur, Max : size_t := 0;
   begin
      C_Pool_Usage (Cur, Max);
      Current_Bytes := Natural (Cur);
      Peak_Bytes := Natural (Max);
   end Pool_Usage;

   procedure Open
     (S           : in out TLS_Stream;
      Hostname    : String;
      CA_Cert     : Byte_Array;
      Config      : TLS_Settings;
      Stat        : out Net_Status;
      Client_Cert : Byte_Array := Empty_Bytes;
      Client_Key  : Byte_Array := Empty_Bytes)
   is
      Temp_Ctx   : constant Slot_Context :=
        (Transport => S.Transport.all'Unchecked_Access,
         Entropy   => Config.Entropy,
         Clock     => Config.Clock);
      Free_Idx   : Integer := -1;
      Out_Slot   : int := -1;
      Mbed_Err   : int := 0;
      Verify_Val : int;
      R          : int;

      CA_Buf     : Byte_Array (1 .. Max_Cert_Staging);
      CA_Addr    : System.Address := System.Null_Address;
      CA_Len     : size_t := 0;
      CC_Buf     : Byte_Array (1 .. Max_Cert_Staging);
      CC_Addr    : System.Address := System.Null_Address;
      CC_Len     : size_t := 0;
      CK_Buf     : Byte_Array (1 .. Max_Cert_Staging);
      CK_Addr    : System.Address := System.Null_Address;
      CK_Len     : size_t := 0;
      Host_Addr  : System.Address := System.Null_Address;
      Clk_Cb     : C_Clock_Fn := null;

      procedure Prepare_Cert
        (Src  : Byte_Array;
         Buf  : out Byte_Array;
         Addr : out System.Address;
         Len  : out size_t;
         Ok   : out Boolean)
      is
      begin
         Buf := [others => 0];
         if Src'Length = 0 then
            Addr := System.Null_Address;
            Len := 0;
            Ok := True;
            return;
         end if;
         if Is_PEM (Src) and then Src (Src'Last) /= 0 then
            if Src'Length + 1 > Buf'Length then
               Addr := System.Null_Address;
               Len := 0;
               Ok := False;
               return;
            end if;
            Buf (1 .. Src'Length) := Src;
            Buf (Src'Length + 1) := 0;
            Addr := Buf (1)'Address;
            Len := size_t (Src'Length + 1);
         else
            Addr := Src (Src'First)'Address;
            Len := size_t (Src'Length);
         end if;
         Ok := True;
      end Prepare_Cert;

      Prep_Ok : Boolean;
   begin
      if S.State /= Closed then
         Stat := In_Use;
         return;
      end if;
      if not S.Transport.Is_Open then
         Stat := Not_Connected;
         return;
      end if;
      if Config.Secure_Element
        and then (not Secure_Element_Attached
                  or else Client_Cert'Length = 0
                  or else Client_Key'Length /= 0
                  or else Config.Secure_Slot > 15)
      then
         Stat := Invalid_Config;
         return;
      end if;
      if not TS.Is_Valid_Open_Config
        (Host            => Hostname,
         Verify          => Config.Verify,
         CA_Cert_Length  => CA_Cert'Length,
         Has_Entropy     => Config.Entropy /= null,
         Client_Cert_Len => Client_Cert'Length,
         Client_Key_Len  =>
           (if Config.Secure_Element then Client_Cert'Length
            else Client_Key'Length))
      then
         Stat := Invalid_Config;
         return;
      end if;

      for I in Slot_Contexts'Range loop
         if Slot_Contexts (I).Transport = null then
            Free_Idx := I;
            exit;
         end if;
      end loop;
      if Free_Idx < 0 then
         Stat := No_Resources;
         return;
      end if;

      Prepare_Cert (CA_Cert, CA_Buf, CA_Addr, CA_Len, Prep_Ok);
      if not Prep_Ok then
         Stat := No_Resources;
         return;
      end if;
      Prepare_Cert (Client_Cert, CC_Buf, CC_Addr, CC_Len, Prep_Ok);
      if not Prep_Ok then
         Stat := No_Resources;
         return;
      end if;
      Prepare_Cert (Client_Key, CK_Buf, CK_Addr, CK_Len, Prep_Ok);
      if not Prep_Ok then
         Stat := No_Resources;
         return;
      end if;

      if Hostname'Length > 0 then
         Host_Addr := Hostname (Hostname'First)'Address;
      end if;

      case Config.Verify is
         when Verify_None     => Verify_Val := 0;
         when Verify_Optional => Verify_Val := 1;
         when Verify_Required => Verify_Val := 2;
      end case;

      if Config.Clock /= null then
         Clk_Cb := Clock_Cb'Access;
      end if;

      Slot_Contexts (Free_Idx) := Temp_Ctx;

      R := C_Open
        (Out_Slot        => Out_Slot,
         Send_Fn         => Bio_Send_Cb'Access,
         Recv_Fn         => Bio_Recv_Cb'Access,
         Bio_Ctx         => Slot_Contexts (Free_Idx)'Address,
         Entropy_Fn      => Entropy_Cb'Access,
         Entropy_Ctx     => Slot_Contexts (Free_Idx)'Address,
         Clock_Fn        => Clk_Cb,
         Clock_Ctx       => Slot_Contexts (Free_Idx)'Address,
         Hostname        => Host_Addr,
         Hostname_Len    => size_t (Hostname'Length),
         CA_Cert         => CA_Addr,
         CA_Cert_Len     => CA_Len,
         Client_Cert     => CC_Addr,
         Client_Cert_Len => CC_Len,
         Client_Key      => CK_Addr,
         Client_Key_Len  => CK_Len,
         Verify_Mode_Val => Verify_Val,
         Use_SE          => (if Config.Secure_Element then 1 else 0),
         Secure_Slot     => int (Config.Secure_Slot),
         Out_Mbedtls_Err => Mbed_Err);

      S.Last_Error := Integer (Mbed_Err);
      S.Verify_Flags := 0;
      TS.Transition_Open (S.State, Integer (R), Stat);
      if Stat = Ok then
         S.Slot := Integer (Out_Slot);
         if S.Slot /= Free_Idx then
            Slot_Contexts (S.Slot) := Temp_Ctx;
            Slot_Contexts (Free_Idx) := (null, null, null);
         end if;
         S.Config := Config;
      else
         Slot_Contexts (Free_Idx) := (null, null, null);
         S.Slot := -1;
      end if;
   end Open;

   procedure Handshake (S : in out TLS_Stream; Stat : out Net_Status) is
      Flags    : Unsigned_32 := 0;
      Mbed_Err : int := 0;
      R        : int;
   begin
      if S.State = Connected then
         Stat := Ok;
         return;
      elsif S.State /= Handshaking or else S.Slot < 0 then
         Stat := Not_Open;
         return;
      end if;

      R := C_Handshake (int (S.Slot), Flags, Mbed_Err);
      S.Verify_Flags := Flags;
      S.Last_Error := Integer (Mbed_Err);
      TS.Transition_Handshake (S.State, Integer (R), Stat);
   end Handshake;

   procedure Close (S : in out TLS_Stream; Stat : out Net_Status) is
   begin
      if S.Slot in C_Slot_Index then
         C_Close (int (S.Slot));
         Slot_Contexts (S.Slot) := (null, null, null);
         S.Slot := -1;
      end if;
      TS.Transition_Close (S.State);
      Stat := Ok;
   end Close;

   function State_Of (S : TLS_Stream) return Session_State is (S.State);
   function Verify_Flags_Of (S : TLS_Stream) return Unsigned_32 is
     (S.Verify_Flags);
   function Last_Error_Of (S : TLS_Stream) return Integer is (S.Last_Error);

   overriding procedure Read
     (S    : in out TLS_Stream;
      Data : out Byte_Array;
      Got  : out Natural;
      Stat : out Net_Status)
   is
      Raw_Got  : size_t := 0;
      Mbed_Err : int := 0;
      R        : int;
   begin
      Got := 0;
      if S.State /= Connected or else S.Slot < 0 then
         Stat := (if S.State = Closed then Not_Open else Not_Connected);
         return;
      end if;
      if Data'Length = 0 then
         Stat := Ok;
         return;
      end if;

      R := C_Read
        (Slot            => int (S.Slot),
         Buf             => Data (Data'First)'Address,
         Len             => size_t (Data'Length),
         Out_Got         => Raw_Got,
         Out_Mbedtls_Err => Mbed_Err);
      S.Last_Error := Integer (Mbed_Err);
      TS.Transition_Read
        (State     => S.State,
         Shim_Code => Integer (R),
         Requested => Data'Length,
         Raw_Got   => Natural (Raw_Got),
         Got       => Got,
         Stat      => Stat);
   end Read;

   overriding procedure Write
     (S    : in out TLS_Stream;
      Data : Byte_Array;
      Sent : out Natural;
      Stat : out Net_Status)
   is
      Raw_Sent : size_t := 0;
      Mbed_Err : int := 0;
      R        : int;
   begin
      Sent := 0;
      if S.State /= Connected or else S.Slot < 0 then
         Stat := (if S.State = Closed then Not_Open else Not_Connected);
         return;
      end if;
      if Data'Length = 0 then
         Stat := Ok;
         return;
      end if;

      R := C_Write
        (Slot            => int (S.Slot),
         Buf             => Data (Data'First)'Address,
         Len             => size_t (Data'Length),
         Out_Sent        => Raw_Sent,
         Out_Mbedtls_Err => Mbed_Err);
      S.Last_Error := Integer (Mbed_Err);
      TS.Transition_Write
        (State     => S.State,
         Shim_Code => Integer (R),
         Requested => Data'Length,
         Raw_Sent  => Natural (Raw_Sent),
         Sent      => Sent,
         Stat      => Stat);
   end Write;

   overriding function Is_Open (S : TLS_Stream) return Boolean is
     (S.State = Handshaking or else S.State = Connected);

   overriding function Available_Of (S : TLS_Stream) return Natural is
   begin
      if S.State /= Connected or else S.Slot < 0 then
         return 0;
      end if;
      return Natural (C_Avail (int (S.Slot)));
   end Available_Of;

   overriding function Space_Of (S : TLS_Stream) return Natural is
   begin
      if S.State /= Connected then
         return 0;
      end if;
      return S.Transport.Space_Of;
   end Space_Of;

   SE_Sign : Sign_Hash_Fn := null;

   procedure Use_Secure_Element
     (Sign : Sign_Hash_Fn; Stat : out Net_Status) is
   begin
      if Sign = null then
         Stat := Invalid_Config;
         return;
      end if;
      SE_Sign := Sign;
      Stat := Ok;
   end Use_Secure_Element;

   function Secure_Element_Attached return Boolean is (SE_Sign /= null);

   procedure Secure_Sign
     (Slot : Natural; Digest : Byte_Array; Signature : out Byte_Array;
      Stat : out Net_Status) is
   begin
      Signature := [others => 0];
      if SE_Sign = null then
         Stat := Not_Open;
         return;
      elsif Digest'Length /= 32 or else Signature'Length /= 64 then
         Stat := Invalid_Config;
         return;
      end if;
      SE_Sign (Slot, Digest, Signature, Stat);
   end Secure_Sign;

   --  Called from the PSA SE driver during CertificateVerify.
   function C_SE_Sign
     (Slot          : unsigned;
      Digest        : System.Address;
      Digest_Len    : size_t;
      Signature     : System.Address;
      Signature_Len : size_t) return int
     with Export, Convention => C, External_Name => "keel_tls_se_sign";

   function C_SE_Sign
     (Slot          : unsigned;
      Digest        : System.Address;
      Digest_Len    : size_t;
      Signature     : System.Address;
      Signature_Len : size_t) return int
   is
      Stat : Net_Status;
   begin
      if System."=" (Digest, System.Null_Address)
        or else System."=" (Signature, System.Null_Address)
        or else Digest_Len /= 32 or else Signature_Len /= 64
      then
         return -1;
      end if;
      declare
         Dig : Byte_Array (1 .. 32) with Import, Address => Digest;
         Sig : Byte_Array (1 .. 64) with Import, Address => Signature;
      begin
         Secure_Sign (Natural (Slot), Dig, Sig, Stat);
      end;
      return (if Stat = Ok then 0 else -1);
   end C_SE_Sign;
end Keel.Net.TLS;
