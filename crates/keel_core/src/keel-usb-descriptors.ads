--  SPDX-License-Identifier: Apache-2.0
--  Keel.USB.Descriptors: what a device tells the host about itself,
--  written as Ada aggregates and turned into the bytes of USB 2.0,
--  9.6. A configuration is a list of items, each a descriptor; Keel
--  works out wTotalLength and bNumInterfaces from the list, and
--  GNATprove shows the numbers it writes are the list's.
package Keel.USB.Descriptors
  with Pure, SPARK_Mode
is
   --  Binary-coded versions: 16#0200# is 2.00
   subtype BCD is Word;

   --  The device descriptor (Table 9-8). String fields are indexes
   --  into the device's strings, 0 for none.
   type Device_Descriptor is record
      USB_Version    : BCD  := 16#0200#;
      Class          : Byte := 0;
      Subclass       : Byte := 0;
      Protocol       : Byte := 0;
      Max_Packet_0   : Byte := 64;
      Vendor         : Word := 0;
      Product        : Word := 0;
      Release        : BCD  := 0;
      Manufacturer   : Byte := 0;
      Product_Name   : Byte := 0;
      Serial_Number  : Byte := 0;
      Configurations : Byte := 1;
   end record;

   subtype Device_Bytes is Byte_Array (0 .. 17);

   function Encode (D : Device_Descriptor) return Device_Bytes
     with Post => Encode'Result (0) = 18
                  and then Encode'Result (1) = Device_Type
                  and then Encode'Result (7) = D.Max_Packet_0;

   --  The items of a configuration (9.6.3 to 9.6.6), the interface
   --  association of the IAD ECN, and the class descriptors of CDC
   --  1.2 (5.2.3) and HID 1.11 (6.2.1) that Keel's classes use
   type Item_Kind is
     (Configuration, Association, Interface_Item, Endpoint_Item,
      CDC_Header, CDC_Call_Management, CDC_Abstract_Control, CDC_Union,
      HID_Descriptor);

   --  bMaxPower counts 2 mA units, up to 500 mA
   subtype Milliamps is Natural range 0 .. 500;
   subtype Interval_Ms is Byte range 1 .. 255;

   type Item (Kind : Item_Kind := Endpoint_Item) is record
      case Kind is
         when Configuration =>
            Value         : Byte      := 1;
            Config_Name   : Byte      := 0;
            Self_Powered  : Boolean   := False;
            Remote_Wakeup : Boolean   := False;
            Max_Power     : Milliamps := 100;
         when Association =>
            First_Interface : Byte := 0;
            Interface_Count : Byte := 1;
            Function_Class  : Byte := 0;
            Function_Sub    : Byte := 0;
            Function_Proto  : Byte := 0;
            Function_Name   : Byte := 0;
         when Interface_Item =>
            Number    : Byte := 0;
            Alternate : Byte := 0;
            Endpoints : Byte := 0;
            Class     : Byte := 0;
            Subclass  : Byte := 0;
            Protocol  : Byte := 0;
            Name      : Byte := 0;
         when Endpoint_Item =>
            Address  : Endpoint      := (0, Data_Out);
            Transfer : Transfer_Type := Bulk;
            Size     : Packet_Length := Max_Packet;
            Interval : Byte          := 0;
         when CDC_Header =>
            CDC_Version : BCD := 16#0120#;
         when CDC_Call_Management =>
            Call_Capabilities : Byte := 0;
            Data_Interface    : Byte := 1;
         when CDC_Abstract_Control =>
            ACM_Capabilities : Byte := 16#02#;
         when CDC_Union =>
            Control_Interface : Byte := 0;
            Subordinate       : Byte := 1;
         when HID_Descriptor =>
            HID_Version   : BCD  := 16#0111#;
            Country       : Byte := 0;
            Report_Length : Word := 0;
      end case;
   end record;

   --  A configuration has at most 64 items
   subtype Item_Index is Positive range 1 .. 64;
   type Item_List is array (Item_Index range <>) of Item;

   --  bLength of each item
   function Length_Of (I : Item) return Positive is
     (case I.Kind is
         when Configuration | Interface_Item | HID_Descriptor => 9,
         when Association => 8,
         when Endpoint_Item => 7,
         when CDC_Header | CDC_Call_Management | CDC_Union => 5,
         when CDC_Abstract_Control => 4);

   --  The lengths of L (L'First .. Upto), and of the whole list
   function Sum (L : Item_List; Upto : Natural) return Natural is
     (if Upto < L'First then 0
      else Sum (L, Upto - 1) + Length_Of (L (Upto)))
     with Pre                =>
            Upto <= L'Last and then Upto + 1 >= L'First,
          Post               => Sum'Result <= 9 * (Upto + 1 - L'First),
          Subprogram_Variant => (Decreases => Upto);

   function Total_Length (L : Item_List) return Natural is
     (if L'Length = 0 then 0 else Sum (L, L'Last));

   --  bNumInterfaces: the interfaces with alternate setting 0
   function Interfaces_In
     (L : Item_List; Upto : Natural) return Natural
   is (if Upto < L'First then 0
       else Interfaces_In (L, Upto - 1)
            + (if L (Upto).Kind = Interface_Item
                 and then L (Upto).Alternate = 0 then 1 else 0))
     with Pre                =>
            Upto <= L'Last and then Upto + 1 >= L'First,
          Post               =>
            Interfaces_In'Result <= Upto + 1 - L'First,
          Subprogram_Variant => (Decreases => Upto);

   --  The configuration descriptor and everything after it, in
   --  order. Into (Into'First .. Last) is the result.
   procedure Encode
     (L    : Item_List;
      Into : out Byte_Array;
      Last : out Natural)
     with Pre  => L'Length >= 1
                  and then L (L'First).Kind = Configuration
                  and then Into'First = 0
                  and then Into'Last >= Total_Length (L) - 1,
          Post => Last + 1 = Total_Length (L)
                  and then Into (0) = 9
                  and then Into (1) = Configuration_Type
                  and then To_Word (Into (2), Into (3))
                           = Word (Total_Length (L))
                  and then Natural (Into (4))
                           = Interfaces_In (L, L'Last);

   --  A configuration the host can read: one Configuration item,
   --  first; each interface followed by as many endpoints as it
   --  says; no endpoint 0 and no address twice
   function Well_Formed (L : Item_List) return Boolean;

   --  String descriptors (9.6.7). Index 0 lists the languages: Keel
   --  offers one, US English, 0409h. The device's strings are one
   --  String, separated by '|', and index N is the N-th of them;
   --  each character becomes two bytes, UTF-16LE, ASCII only.
   Separator : constant Character := '|';
   English   : constant Word := 16#0409#;

   --  At most 126 characters, since bLength is a byte
   Max_String_Length : constant := 126;

   procedure Encode_String
     (Strings : String;
      Index   : Byte;
      Into    : out Byte_Array;
      Last    : out Natural;
      Found   : out Boolean)
     with Pre  => Into'First = 0 and then Into'Last >= 253
                  and then Strings'First = 1
                  and then Strings'Last in 0 .. 4096,
          Post => (if Found then Last in 1 .. 253
                   and then Last + 1 = Natural (Into (0))
                   and then Into (1) = String_Type
                   else Last = 0);
end Keel.USB.Descriptors;
