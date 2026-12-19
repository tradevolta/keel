--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.TLS (experimental): MCU-agnostic mbedTLS 3.6 LTS client
--  stream wrapping any Keel.Net.Stream.Stream_Handle (decisions 4, 7
--  and 8 of docs/design/iot-networking.md).
--
--  Zero C heap allocations (uses mbedTLS's static buffer allocator),
--  zero OS or MCU dependencies. Entropy and optional wall-clock time
--  are supplied via pluggable callbacks so the same crate runs on
--  host, RP2350, STM32G4, ESP32-P4 and ESP32-S3.
with Interfaces;
with Keel.Net.Stream;
with Keel.Net.TLS_State;

package Keel.Net.TLS is
   subtype Session_State is Keel.Net.TLS_State.TLS_State;
   subtype Verify_Mode is Keel.Net.TLS_State.Verify_Mode;

   Closed      : Session_State renames Keel.Net.TLS_State.Closed;
   Handshaking : Session_State renames Keel.Net.TLS_State.Handshaking;
   Connected   : Session_State renames Keel.Net.TLS_State.Connected;
   Failed      : Session_State renames Keel.Net.TLS_State.Failed;

   Verify_None     : Verify_Mode renames Keel.Net.TLS_State.Verify_None;
   Verify_Optional : Verify_Mode renames Keel.Net.TLS_State.Verify_Optional;
   Verify_Required : Verify_Mode renames Keel.Net.TLS_State.Verify_Required;

   Empty_Bytes : constant Byte_Array (1 .. 0) := [others => 0];

   --  Pluggable hardware/OS entropy source. Must fill Data with
   --  cryptographically strong random bytes and set Stat := Ok.
   type Entropy_Source is access procedure
     (Data : out Byte_Array; Stat : out Net_Status);

   --  Optional pluggable wall-clock returning Unix epoch seconds (> 0)
   --  for X.509 certificate validity checks (notBefore / notAfter).
   --  A null callback (or returning 0) skips certificate date checks.
   type Clock_Source is access function return Interfaces.Integer_64;

   type TLS_Settings is record
      Verify  : Verify_Mode    := Verify_Required;
      Entropy : Entropy_Source := null;
      Clock   : Clock_Source   := null;
      --  When True, client authentication signs through the PSA
      --  secure-element driver (ATECC608B) instead of a software key.
      --  Client_Cert is still required; Client_Key stays empty.
      --  Secure_Slot is the element key slot used for the handshake.
      Secure_Element : Boolean := False;
      Secure_Slot    : Natural := 0;
   end record;

   --  Attach the ATECC608B (or a host model of it) as the PSA secure
   --  element. Call before the first TLS Open so the driver can be
   --  registered, and before Open of a session that sets Secure_Element.
   --  Sign_Hash is the PSA driver entry: 32-byte digest, 64-byte R||S.
   type Sign_Hash_Fn is access procedure
     (Slot : Natural; Digest : Byte_Array; Signature : out Byte_Array;
      Stat : out Net_Status);

   procedure Use_Secure_Element
     (Sign : Sign_Hash_Fn; Stat : out Net_Status);

   function Secure_Element_Attached return Boolean;

   procedure Secure_Sign
     (Slot : Natural; Digest : Byte_Array; Signature : out Byte_Array;
      Stat : out Net_Status);

   --  Optionally supply a caller-owned static buffer for mbedTLS's
   --  buffer allocator before opening the first TLS session. If not
   --  called, Keel.Net.TLS uses its built-in 96 KB static pool.
   procedure Init_Pool
     (Buffer : not null access Byte_Array; Stat : out Net_Status);

   --  Current and peak bytes used in the static mbedTLS buffer pool.
   procedure Pool_Usage
     (Current_Bytes : out Natural; Peak_Bytes : out Natural);

   type TLS_Stream (Transport : not null access Stream.Stream_Handle'Class) is
     new Stream.Stream_Handle with private;

   --  Configure a TLS client session over an already-connected
   --  Transport stream. CA_Cert (and optional Client_Cert/Client_Key)
   --  may be PEM or DER. Does not block; call Handshake until Ok.
   procedure Open
     (S           : in out TLS_Stream;
      Hostname    : String;
      CA_Cert     : Byte_Array;
      Config      : TLS_Settings;
      Stat        : out Net_Status;
      Client_Cert : Byte_Array := Empty_Bytes;
      Client_Key  : Byte_Array := Empty_Bytes);

   --  Drive the non-blocking TLS handshake one step. Returns
   --  Would_Block while waiting for Transport; call Poll on the
   --  underlying network handle and retry. Returns Ok once Connected,
   --  or Security_Error if certificate verification or handshake fails.
   procedure Handshake (S : in out TLS_Stream; Stat : out Net_Status);

   --  Send best-effort close_notify and release the session slot.
   procedure Close (S : in out TLS_Stream; Stat : out Net_Status);

   function State_Of (S : TLS_Stream) return Session_State;
   function Verify_Flags_Of (S : TLS_Stream) return Interfaces.Unsigned_32;
   function Last_Error_Of (S : TLS_Stream) return Integer;

   overriding procedure Read
     (S    : in out TLS_Stream;
      Data : out Byte_Array;
      Got  : out Natural;
      Stat : out Net_Status);

   overriding procedure Write
     (S    : in out TLS_Stream;
      Data : Byte_Array;
      Sent : out Natural;
      Stat : out Net_Status);

   overriding function Is_Open (S : TLS_Stream) return Boolean;
   overriding function Available_Of (S : TLS_Stream) return Natural;
   overriding function Space_Of (S : TLS_Stream) return Natural;

private
   type TLS_Stream (Transport : not null access Stream.Stream_Handle'Class) is
     new Stream.Stream_Handle with record
      State        : Session_State := Closed;
      Slot         : Integer := -1;
      Verify_Flags : Interfaces.Unsigned_32 := 0;
      Last_Error   : Integer := 0;
      Config       : TLS_Settings;
   end record;
end Keel.Net.TLS;
