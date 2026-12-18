--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.TLS_State (experimental): proved SPARK state machine,
--  configuration checks and error mapping for Keel.Net.TLS. Kept
--  separate from the C FFI body so GNATprove proves every transition
--  and bounds check free of run-time errors.
package Keel.Net.TLS_State
  with Pure, SPARK_Mode
is
   type TLS_State is (Closed, Handshaking, Connected, Failed);

   type Verify_Mode is (Verify_None, Verify_Optional, Verify_Required);

   Max_Sessions        : constant := 4;
   Max_Hostname_Length : constant := 253;

   --  Shim return codes matching keel_tls_shim.h
   Shim_Ok           : constant := 0;
   Shim_Want_Read    : constant := -1;
   Shim_Want_Write   : constant := -2;
   Shim_Eof          : constant := -3;
   Shim_No_Slot      : constant := -4;
   Shim_Bad_Arg      : constant := -5;
   Shim_Not_Open     : constant := -6;
   Shim_Bad_Cert     : constant := -7;
   Shim_Verify_Fail  : constant := -8;
   Shim_Handshake    : constant := -9;
   Shim_No_Mem       : constant := -10;
   Shim_Io_Err       : constant := -11;
   Shim_Conn_Reset   : constant := -12;
   Shim_No_Pool      : constant := -13;

   --  Validate SNI / certificate hostname: printable ASCII, no NUL or
   --  whitespace, length 1 .. Max_Hostname_Length.
   function Is_Valid_Hostname (Host : String) return Boolean;

   --  Check whether a hostname is acceptable for the given verify mode.
   --  Verify_Required requires a valid non-empty hostname; empty is
   --  permitted only when Verify_Mode is Verify_None or Verify_Optional.
   function Is_Valid_Open_Config
     (Host            : String;
      Verify          : Verify_Mode;
      CA_Cert_Length  : Natural;
      Has_Entropy     : Boolean;
      Client_Cert_Len : Natural;
      Client_Key_Len  : Natural) return Boolean;

   --  Map a shim return code to Keel.Net.Net_Status.
   function Map_Shim_Code (Code : Integer) return Net_Status;

   --  Proved session state transitions
   procedure Transition_Open
     (State     : in out TLS_State;
      Shim_Code : Integer;
      Stat      : out Net_Status)
     with Pre  => State = Closed,
          Post => (if Stat = Ok then State = Handshaking
                   else State = Closed);

   procedure Transition_Handshake
     (State     : in out TLS_State;
      Shim_Code : Integer;
      Stat      : out Net_Status)
     with Pre  => State = Handshaking,
          Post => (if Stat = Ok then State = Connected
                   elsif Stat = Would_Block then State = Handshaking
                   else State = Failed);

   procedure Transition_Read
     (State     : in out TLS_State;
      Shim_Code : Integer;
      Requested : Natural;
      Raw_Got   : Natural;
      Got       : out Natural;
      Stat      : out Net_Status)
     with Pre  => State = Connected,
          Post => Got <= Requested
                  and then (if Stat /= Ok then Got = 0)
                  and then (if Stat = Ok or else Stat = Would_Block
                            then State = Connected
                            else State = Failed);

   procedure Transition_Write
     (State     : in out TLS_State;
      Shim_Code : Integer;
      Requested : Natural;
      Raw_Sent  : Natural;
      Sent      : out Natural;
      Stat      : out Net_Status)
     with Pre  => State = Connected,
          Post => Sent <= Requested
                  and then (if Stat /= Ok then Sent = 0)
                  and then (if Stat = Ok or else Stat = Would_Block
                            then State = Connected
                            else State = Failed);

   procedure Transition_Close (State : out TLS_State)
     with Post => State = Closed;
end Keel.Net.TLS_State;
