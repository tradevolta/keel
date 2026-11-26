--  SPDX-License-Identifier: Apache-2.0
--  Keel.USB: a full-speed USB device, the portable part. Endpoints,
--  the setup packet and its fields, the request and descriptor
--  codes of USB 2.0, chapter 9, and the signature a device
--  controller provides. Keel.USB.Descriptors turns descriptors
--  written as Ada aggregates into bytes; Keel.USB.Device answers
--  the standard requests; its children are the stack, CDC-ACM and
--  HID. The controllers are Keel.USB.RP2350 and Keel.USB.STM32G4.
with Interfaces;

package Keel.USB
  with Pure, SPARK_Mode
is
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_16;
   subtype Byte is Interfaces.Unsigned_8;
   subtype Word is Interfaces.Unsigned_16;
   type Byte_Array is array (Natural range <>) of Byte;

   --  An endpoint: a number and a direction. OUT and IN are the
   --  host's words: OUT carries data to the device, IN to the host.
   type Endpoint_Number is range 0 .. 15;
   type Direction is (Data_Out, Data_In);

   type Endpoint is record
      Number : Endpoint_Number := 0;
      Dir    : Direction       := Data_Out;
   end record;

   --  bEndpointAddress: the number, and bit 7 set for IN (9.6.6)
   function Address_Byte (E : Endpoint) return Byte is
     (Byte (E.Number) + (if E.Dir = Data_In then 16#80# else 0));

   function From_Address_Byte (B : Byte) return Endpoint is
     ((Number => Endpoint_Number (B and 16#0F#),
       Dir    => (if B >= 16#80# then Data_In else Data_Out)));

   --  bmAttributes bits 1:0
   type Transfer_Type is (Control, Isochronous, Bulk, Interrupt);

   --  A full-speed packet on a control, bulk or interrupt endpoint
   --  carries at most 64 bytes (5.5.3, 5.7.3, 5.8.3)
   Max_Packet : constant := 64;
   subtype Packet_Length is Natural range 0 .. Max_Packet;

   --  The address the host gives in SET_ADDRESS; 0 until then
   type Device_Address is range 0 .. 127;

   --  The setup packet, the eight bytes that start every control
   --  transfer (9.3, Table 9-2): bmRequestType split into its three
   --  fields, then bRequest, wValue, wIndex and wLength.
   type Request_Kind is (Standard, Class, Vendor, Reserved);
   type Recipient is (To_Device, To_Interface, To_Endpoint, To_Other);

   type Setup_Packet is record
      To_Host : Boolean      := False;
      Kind    : Request_Kind := Standard;
      Target  : Recipient    := To_Device;
      Raw_To  : Byte         := 0;
      Request : Byte         := 0;
      Value   : Word         := 0;
      Index   : Word         := 0;
      Length  : Word         := 0;
   end record;

   subtype Setup_Bytes is Byte_Array (0 .. 7);

   --  Fields are little-endian. Recipients 4 to 31 are reserved:
   --  Target is To_Other and Raw_To keeps the number.
   function High (W : Word) return Byte is (Byte (W / 256));
   function Low (W : Word) return Byte is (Byte (W mod 256));
   function To_Word (Lo, Hi : Byte) return Word is
     (Word (Hi) * 256 + Word (Lo))
     with Post => Low (To_Word'Result) = Lo
                  and then High (To_Word'Result) = Hi;

   function Type_Byte (S : Setup_Packet) return Byte is
     ((if S.To_Host then 16#80# else 0)
      + Byte (Request_Kind'Pos (S.Kind)) * 32
      + (if S.Target = To_Other and then S.Raw_To in 3 .. 31
         then S.Raw_To
         else Byte (Recipient'Pos (S.Target))));

   function Encode (S : Setup_Packet) return Setup_Bytes is
     ([Type_Byte (S), S.Request, Low (S.Value), High (S.Value),
       Low (S.Index), High (S.Index), Low (S.Length),
       High (S.Length)]);

   --  Decode and Encode are inverses: no bit of the eight is lost
   function Decode (B : Setup_Bytes) return Setup_Packet
     with Post => Encode (Decode'Result) = B;

   --  bRequest for the standard requests (Table 9-4)
   Get_Status        : constant Byte := 0;
   Clear_Feature     : constant Byte := 1;
   Set_Feature       : constant Byte := 3;
   Set_Address       : constant Byte := 5;
   Get_Descriptor    : constant Byte := 6;
   Set_Descriptor    : constant Byte := 7;
   Get_Configuration : constant Byte := 8;
   Set_Configuration : constant Byte := 9;
   Get_Interface     : constant Byte := 10;
   Set_Interface     : constant Byte := 11;
   Synch_Frame       : constant Byte := 12;

   --  Descriptor types (Table 9-5), and the interface association
   --  descriptor of the IAD ECN
   Device_Type        : constant Byte := 1;
   Configuration_Type : constant Byte := 2;
   String_Type        : constant Byte := 3;
   Interface_Type     : constant Byte := 4;
   Endpoint_Type      : constant Byte := 5;
   Qualifier_Type     : constant Byte := 6;
   Association_Type   : constant Byte := 16#0B#;

   --  Feature selectors (Table 9-6)
   Endpoint_Halt : constant Word := 0;
   Remote_Wakeup : constant Word := 1;

   --  What a controller reports, one event at a time. Setup: a setup
   --  packet arrived on endpoint 0. Sent: the host took the packet
   --  queued on an IN endpoint. Received: a packet arrived on an OUT
   --  endpoint, Count bytes, waiting for Take.
   type Event_Kind is
     (None, Bus_Reset, Setup, Sent, Received, Suspend, Resume);

   type Event (Kind : Event_Kind := None) is record
      case Kind is
         when Setup =>
            Packet : Setup_Bytes := [others => 0];
         when Sent =>
            In_Number : Endpoint_Number := 0;
         when Received =>
            Out_Number : Endpoint_Number := 0;
            Count      : Packet_Length   := 0;
         when others =>
            null;
      end case;
   end record;

   --  What the device stack needs from a controller. Endpoint 0 is
   --  open from Connect; Open opens the others. The controller keeps
   --  the data toggles. Stall with On => False clears a halt and
   --  sets the endpoint's toggle back to DATA0 (9.4.5).
   generic
      type Controller (<>) is limited private;
      with procedure Poll (C : in out Controller; E : out Event);
      with procedure Open
        (C    : in out Controller;
         E    : Endpoint;
         Kind : Transfer_Type;
         Size : Packet_Length);
      with procedure Send
        (C : in out Controller; N : Endpoint_Number; Data : Byte_Array);
      with procedure Arm (C : in out Controller; N : Endpoint_Number);
      with procedure Take
        (C     : in out Controller;
         N     : Endpoint_Number;
         Data  : out Byte_Array;
         Count : out Packet_Length);
      with procedure Stall
        (C : in out Controller; E : Endpoint; On : Boolean);
      with procedure Set_Address
        (C : in out Controller; A : Device_Address);
      with procedure Connect (C : in out Controller; On : Boolean);
   package Controller_Signature is
      pragma Warnings (Off, Poll);
      pragma Warnings (Off, Open);
      pragma Warnings (Off, Send);
      pragma Warnings (Off, Arm);
      pragma Warnings (Off, Take);
      pragma Warnings (Off, Stall);
      pragma Warnings (Off, Set_Address);
      pragma Warnings (Off, Connect);
   end Controller_Signature;
end Keel.USB;
