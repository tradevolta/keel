--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.CoAP (experimental): a CoAP client (RFC 7252) in SPARK
--  and proved free of run-time errors. Confirmable messages are
--  retransmitted a bounded number of times. Header, token and option
--  parsing stay inside the datagram.
with Interfaces; use Interfaces;
with Keel.Time;

package Keel.Net.CoAP
  with SPARK_Mode
is
   use type Keel.Time.Time;

   Version : constant := 1;
   Max_Token : constant := 8;
   Max_Options : constant := 8;
   ACK_Timeout : constant Keel.Time.Time_Span :=
     Keel.Time.Milliseconds (2_000);
   Max_Retransmit : constant := 4;

   type Msg_Type is (Confirmable, Non_Confirmable, Acknowledgement, Reset);
   type Class_Code is range 0 .. 7;
   type Detail_Code is range 0 .. 31;

   type Client_State is (Idle, Awaiting, Complete, Failed);

   subtype Buffer_Size is Positive range 16 .. 2**16;
   type Client (Rx_Size : Buffer_Size; Tx_Size : Buffer_Size)
   is limited private;

   function Valid (C : Client) return Boolean;

   procedure Start
     (C : in out Client; Now : Keel.Time.Time; Stat : out Net_Status)
     with Post => Valid (C);

   --  Build a CON GET or PUT into the client's TX buffer
   procedure Request
     (C : in out Client; Code_Class : Class_Code; Code_Detail : Detail_Code;
      Msg_Id : Unsigned_16; Token : Byte_Array; Path : String;
      Payload : Byte_Array; Now : Keel.Time.Time; Stat : out Net_Status)
     with Pre  => Valid (C) and then Token'Length <= Max_Token
                    and then Path'Length <= 12
                    and then (Path'Length = 0
                              or else Path'First in 1 .. 1_000)
                    and then Payload'Length <= C.Tx_Size
                    and then Now <= Keel.Time.Max_Clock,
          Post => Valid (C);

   function Tx_Data (C : Client) return Byte_Array
     with Pre => Valid (C);
   function Tx_Length (C : Client) return Natural
     with Pre => Valid (C);

   --  Feed a received datagram; parse header, token, options
   procedure On_Datagram
     (C : in out Client; Data : Byte_Array; Now : Keel.Time.Time;
      Stat : out Net_Status)
     with Pre  => Valid (C),
          Post => Valid (C);

   procedure Tick
     (C : in out Client; Now : Keel.Time.Time; Retransmit : out Boolean)
     with Pre  => Valid (C) and then Now <= Keel.Time.Max_Clock,
          Post => Valid (C);

   function State_Of (C : Client) return Client_State
     with Pre => Valid (C);
   function Code_Of (C : Client) return Natural
     with Pre => Valid (C);
   function Payload_Of (C : Client) return Byte_Array
     with Pre => Valid (C);

   --  Parsers for tests
   type Parse_Status is (Ok, Incomplete, Malformed);

   procedure Parse_Header
     (Data : Byte_Array; T : out Msg_Type; TKL : out Natural;
      Code : out Natural; Msg_Id : out Unsigned_16; Stat : out Parse_Status)
     with Post => TKL <= Max_Token
                  and then (if Stat = Ok then Data'Length >= 4 + TKL);

private
   type Client (Rx_Size : Buffer_Size; Tx_Size : Buffer_Size) is limited record
      State     : Client_State := Idle;
      Tx        : Byte_Array (1 .. Tx_Size) := [others => 0];
      Tx_Len    : Natural := 0;
      Rx        : Byte_Array (1 .. Rx_Size) := [others => 0];
      Rx_Len    : Natural := 0;
      Pay_First : Natural := 0;
      Pay_Last  : Natural := 0;
      Msg_Id    : Unsigned_16 := 0;
      Tries     : Natural := 0;
      Deadline  : Keel.Time.Time := 0;
      Code      : Natural := 0;
      Opened    : Boolean := False;
   end record;

   function Valid (C : Client) return Boolean is
     (C.Tx_Len <= C.Tx_Size
      and then C.Rx_Len <= C.Rx_Size
      and then C.Tries <= Max_Retransmit
      and then C.Pay_First in 1 .. C.Rx_Size + 1
      and then C.Pay_Last <= C.Rx_Size);
   function State_Of (C : Client) return Client_State is (C.State);
   function Code_Of (C : Client) return Natural is (C.Code);
   function Tx_Length (C : Client) return Natural is (C.Tx_Len);
end Keel.Net.CoAP;
