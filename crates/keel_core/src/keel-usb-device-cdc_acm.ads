--  SPDX-License-Identifier: Apache-2.0
--  Keel.USB.Device.CDC_ACM: a serial port, as the Communications
--  Device Class's Abstract Control Model describes one (CDC 1.2 and
--  its PSTN subclass document, 1.2). Codes, the line coding and the
--  control line state, and which requests the port answers. The
--  port itself is Keel.USB.Device.CDC_ACM.Serial.
with Interfaces;

package Keel.USB.Device.CDC_ACM
  with Pure, SPARK_Mode
is
   use type Interfaces.Unsigned_32;

   --  Class codes (CDC 1.2, Tables 2, 4 and 6)
   Communications_Class : constant Byte := 16#02#;
   ACM_Subclass         : constant Byte := 16#02#;
   Data_Class           : constant Byte := 16#0A#;

   --  Class requests (PSTN 1.2, Table 13)
   Set_Line_Coding        : constant Byte := 16#20#;
   Get_Line_Coding        : constant Byte := 16#21#;
   Set_Control_Line_State : constant Byte := 16#22#;
   Send_Break             : constant Byte := 16#23#;

   --  bmCapabilities of the ACM descriptor: bit 1, the three line
   --  requests above (PSTN 1.2, Table 4)
   Line_Requests : constant Byte := 16#02#;

   --  The line coding (PSTN 1.2, 6.3.11, Table 17): what the host's
   --  terminal asked for. A USB serial port has no baud rate of its
   --  own, so Keel keeps it and shows it, and changes nothing.
   type Stop_Bits is (One, One_And_A_Half, Two);
   type Parity_Kind is (None, Odd, Even, Mark, Space);
   subtype Data_Bits is Byte
     with Static_Predicate => Data_Bits in 5 | 6 | 7 | 8 | 16;

   type Line_Coding is record
      Rate   : Interfaces.Unsigned_32 := 115_200;
      Stop   : Stop_Bits              := One;
      Parity : Parity_Kind            := None;
      Bits   : Data_Bits              := 8;
   end record;

   subtype Coding_Bytes is Byte_Array (0 .. 6);

   function Encode (L : Line_Coding) return Coding_Bytes;

   --  Valid: B is a line coding; otherwise L is the default
   procedure Decode
     (B : Coding_Bytes; L : out Line_Coding; Valid : out Boolean)
     with Post => (if Valid then Encode (L) = B);

   --  SET_CONTROL_LINE_STATE's wValue (6.3.12): bit 0 DTR, which a
   --  terminal sets when it opens the port; bit 1 RTS
   type Line_State is record
      DTR : Boolean := False;
      RTS : Boolean := False;
   end record;

   function State_Of (Value : Word) return Line_State is
     ((DTR => (Value and 1) /= 0, RTS => (Value and 2) /= 0));

   --  The requests the port answers; anything else is refused
   function Decide (S : Setup_Packet) return Class_Action is
     (if S.Kind /= Class or else S.Target /= To_Interface then Refuse
      elsif S.Request = Set_Line_Coding then
        (if not S.To_Host and then S.Length = 7 then Expect_Data
         else Refuse)
      elsif S.Request = Get_Line_Coding then
        (if S.To_Host and then S.Length > 0 then Send_Data
         else Refuse)
      elsif S.Request in Set_Control_Line_State | Send_Break then
        (if not S.To_Host and then S.Length = 0 then Status_Only
         else Refuse)
      else Refuse);
end Keel.USB.Device.CDC_ACM;
