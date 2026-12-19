--  SPDX-License-Identifier: Apache-2.0
--  Keel.Telephony: the transport-independent cellular modem state.
--  A modem driver polls this state through explicit AT commands. These
--  parsers never wait, allocate memory or raise on malformed input.
package Keel.Telephony
  with Pure, SPARK_Mode
is
   --  The first seven literals match Keel.Device.Status in the same
   --  order. Device-layer values map to them by name, not by an
   --  unsafe array conversion.
   type Status is
     (Ok,
      In_Use,
      Not_Open,
      Not_Supported,
      Invalid_Config,
      Io_Error,
      Not_Ready,
      Timeout,
      Would_Block,
      Busy,
      No_Resources,
      Overflow,
      Malformed_Response,
      Modem_Error,
      SIM_Not_Ready,
      Not_Registered,
      Failed);

   type Modem_State is
     (Closed, Probing, SIM_Ready, Registered, Failed);
   type SIM_State is (Unknown, Ready, Missing, Locked);
   type Network_State is
     (Unknown, Searching, Home, Roaming, Denied);

   function Is_Registered (N : Network_State) return Boolean is
     (N in Home | Roaming);

   subtype Signal_Level is Natural range 0 .. 31;
   type Signal_Quality is record
      Valid : Boolean := False;
      Level : Signal_Level := 0;
   end record;
   Unknown_Signal : constant Signal_Quality := (others => <>);

   --  RSSI in whole dBm for an observed CSQ level. A modem reports
   --  0 .. 31; this function does not extend that range or precision.
   function RSSI_Dbm (Signal : Signal_Quality) return Integer is
     (-113 + 2 * Integer (Signal.Level))
     with Pre => Signal.Valid;

   type Reading is record
      State   : Modem_State := Closed;
      SIM     : SIM_State := Unknown;
      Packet  : Network_State := Unknown;
      Circuit : Network_State := Unknown;
      Signal  : Signal_Quality := Unknown_Signal;
   end record;
   No_Reading : constant Reading := (others => <>);

   Max_Line_Length : constant := 256;

   --  Case-sensitive prefix matching, without forming a substring.
   function Starts_With (Text, Prefix : String) return Boolean is
     (Text'Length >= Prefix'Length
      and then (Prefix'Length = 0
                or else Text (Text'First .. Text'First - 1 + Prefix'Length)
                        = Prefix));

   --  Line is a CR/LF-framed +CPIN result. Locked covers a SIM PIN,
   --  PUK, PH-SIM or network-lock request. NOT READY is Unknown:
   --  initialization is not the same as no SIM being inserted.
   procedure Parse_SIM_Line
     (Line : String; SIM : out SIM_State; Found : out Boolean)
     with Pre  => Line'First in 1 .. Max_Line_Length
                   and then Line'Last <= Max_Line_Length,
          Post => (if not Found then SIM = Unknown);

   --  Tag is "+CREG", "+CGREG" or another 27.007 registration tag.
   --  Accept <stat> and <n>,<stat> forms. Both query and unsolicited
   --  forms occur. Callers decide whether the line answers a command
   --  or updates registration asynchronously.
   procedure Parse_Registration_Line
     (Line : String; Tag : String;
      Network : out Network_State; Found : out Boolean)
     with Pre  => Line'First in 1 .. Max_Line_Length
                   and then Tag'First in 1 .. 16
                   and then Tag'Last <= 16
                   and then Line'Last <= Max_Line_Length,
          Post => (if not Found then Network = Unknown);

   --  The first field of +CSQ is 0 .. 31 or 99. Found means a
   --  syntactically valid level, not that a radio signal exists.
   procedure Parse_Signal_Line
     (Line : String; Signal : out Signal_Quality; Found : out Boolean)
     with Pre  => Line'First in 1 .. Max_Line_Length
                   and then Line'Last <= Max_Line_Length,
          Post => (if not Found then Signal = Unknown_Signal);

   --  Bounded unsigned decimal parsing for a complete field. The
   --  empty string, sign, whitespace and trailing characters are not
   --  numbers. Leading zeroes are allowed. Values above Max stop.
   --  The bound keeps the parser within 32-bit Natural arithmetic.
   procedure Parse_Number
     (Text : String; Max : Natural; Value : out Natural; Found : out Boolean)
     with Pre  => Text'First in 1 .. Max_Line_Length and then Max <= 99_999_999,
          Post => (if Found then Value <= Max);
end Keel.Telephony;
