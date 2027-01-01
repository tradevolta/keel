--  SPDX-License-Identifier: Apache-2.0
package body Keel.BLE.AD
  with SPARK_Mode
is
   procedure Reset (C : out Cursor) is
   begin
      C.Used := 0;
   end Reset;

   procedure Append
     (Payload  : in out Byte_Array;
      C        : in out Cursor;
      AD_Type  : Byte;
      Data     : Byte_Array;
      Stat     : out Codec_Status)
   is
      Need : constant Natural := 2 + Data'Length;
   begin
      if C.Used + Need > Max_AD then
         Stat := No_Room;
         return;
      end if;
      Payload (Payload'First + C.Used) := Byte (Data'Length + 1);
      Payload (Payload'First + C.Used + 1) := AD_Type;
      if Data'Length > 0 then
         for I in Data'Range loop
            pragma Loop_Invariant
              (Payload'First + C.Used + 2 + (I - Data'First)
               <= Payload'Last);
            Payload (Payload'First + C.Used + 2 + (I - Data'First)) :=
              Data (I);
         end loop;
      end if;
      C.Used := C.Used + Need;
      Stat := Ok;
   end Append;

   procedure Append_Flags
     (Payload : in out Byte_Array;
      C       : in out Cursor;
      Flags   : Byte;
      Stat    : out Codec_Status)
   is
      D : Byte_Array (0 .. 0) := [others => 0];
   begin
      D (0) := Flags;
      Append (Payload, C, AD_Flags, D, Stat);
   end Append_Flags;

   procedure Append_Name
     (Payload : in out Byte_Array;
      C       : in out Cursor;
      Name    : String;
      Stat    : out Codec_Status)
   is
      D : Byte_Array (0 .. 28) := [others => 0];
   begin
      if Name'Length = 0 or else Name'Length > 29 then
         Stat := Invalid;
         return;
      end if;
      for I in Name'Range loop
         pragma Loop_Invariant (I - Name'First <= 28);
         D (I - Name'First) := Character'Pos (Name (I));
      end loop;
      Append (Payload, C, AD_Complete_Name, D (0 .. Name'Length - 1), Stat);
   end Append_Name;

   procedure Append_UUID16
     (Payload : in out Byte_Array;
      C       : in out Cursor;
      UUID    : Unsigned_16;
      Stat    : out Codec_Status)
   is
      D : Byte_Array (0 .. 1) := [others => 0];
   begin
      D (0) := Byte (UUID and 16#FF#);
      D (1) := Byte (Shift_Right (UUID, 8) and 16#FF#);
      Append (Payload, C, AD_Complete_UUID16, D, Stat);
   end Append_UUID16;

   procedure Append_UUID128
     (Payload : in out Byte_Array;
      C       : in out Cursor;
      UUID    : UUID_128;
      Stat    : out Codec_Status)
   is
      D : Byte_Array (0 .. 15) := [others => 0];
   begin
      for I in UUID'Range loop
         D (I - 1) := UUID (I);
      end loop;
      Append (Payload, C, AD_Complete_UUID128, D, Stat);
   end Append_UUID128;

   procedure Next
     (Payload    : Byte_Array;
      Used       : Natural;
      Offset     : in out Natural;
      AD_Type    : out Byte;
      Data_First : out Natural;
      Data_Last  : out Natural;
      Data_Len   : out Natural;
      Stat       : out Codec_Status)
   is
      Len : Natural;
   begin
      AD_Type := 0;
      Data_First := 0;
      Data_Last := 0;
      Data_Len := 0;
      if Offset = Used then
         Stat := Invalid;  --  no more structures
         return;
      end if;
      --  Need at least a Length octet
      if Offset + 1 > Used then
         Stat := Malformed;
         return;
      end if;
      Len := Natural (Payload (Payload'First + Offset));
      if Len = 0 then
         --  padding: rest of the payload is zero
         Offset := Used;
         Stat := Invalid;
         return;
      end if;
      if Offset + 1 + Len > Used then
         Stat := Malformed;
         return;
      end if;
      AD_Type := Payload (Payload'First + Offset + 1);
      Data_Len := Len - 1;
      if Data_Len > 0 then
         Data_First := Payload'First + Offset + 2;
         Data_Last := Payload'First + Offset + Len;
      end if;
      Offset := Offset + 1 + Len;
      Stat := Ok;
   end Next;
end Keel.BLE.AD;
