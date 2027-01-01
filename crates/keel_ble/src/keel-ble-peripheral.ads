--  SPDX-License-Identifier: Apache-2.0
--  Keel.BLE.Peripheral (experimental): a polled LE peripheral that
--  advertises a name and serves one GATT characteristic. No pairing,
--  no heap, no exceptions. Drive it with Service after Open.
with Interfaces; use Interfaces;
with Keel.BLE.Transport;

package Keel.BLE.Peripheral is

   type State is
     (Idle, Starting, Advertising, Connected, Failed);

   type Peripheral_Handle
     (Transport : not null access
        Keel.BLE.Transport.Transport_Handle'Class)
   is limited private;

   --  Name is the Complete Local Name in the advertisement (1..20).
   --  Service and Characteristic are 128-bit UUIDs, ATT order.
   procedure Open
     (P               : in out Peripheral_Handle;
      Name            : String;
      Service         : UUID_128;
      Characteristic  : UUID_128;
      Value           : Byte_Array;
      Stat            : out BLE_Status);

   procedure Close (P : in out Peripheral_Handle; Stat : out BLE_Status);

   --  One poll: HCI bring-up, events, ATT requests
   procedure Service (P : in out Peripheral_Handle; Stat : out BLE_Status);

   function State_Of (P : Peripheral_Handle) return State;
   function Address_Of (P : Peripheral_Handle) return BD_Addr;
   function Value_Of (P : Peripheral_Handle) return Byte_Array;
   function Value_Len_Of (P : Peripheral_Handle) return Natural;

   procedure Set_Value
     (P : in out Peripheral_Handle; Value : Byte_Array; Stat : out BLE_Status);

private
   Max_Value : constant := 20;

   type Peripheral_Handle
     (Transport : not null access
        Keel.BLE.Transport.Transport_Handle'Class)
   is limited record
      St          : State := Idle;
      Step        : Natural := 0;
      Waiting     : Boolean := False;
      Addr        : BD_Addr := No_Addr;
      Name        : String (1 .. 20) := [others => ' '];
      Name_Len    : Natural := 0;
      Service     : UUID_128 := [others => 0];
      Char_UUID   : UUID_128 := [others => 0];
      Value       : Byte_Array (0 .. Max_Value - 1) := [others => 0];
      Value_Len   : Natural := 0;
      Conn        : Unsigned_16 := 0;
      MTU         : Unsigned_16 := 23;
   end record;
end Keel.BLE.Peripheral;
