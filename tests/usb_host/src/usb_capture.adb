--  SPDX-License-Identifier: Apache-2.0
with Ada.Streams;           use Ada.Streams;
with Ada.Streams.Stream_IO; use Ada.Streams.Stream_IO;
with Interfaces;            use Interfaces;

package body USB_Capture is
   File  : File_Type;
   URB   : Unsigned_64 := 16#FFFF_8880_0000_0000#;
   Clock : Unsigned_32 := 0;

   procedure Put (V : Unsigned_64; Size : Positive) is
      B : Stream_Element_Array (1 .. Stream_Element_Offset (Size));
      X : Unsigned_64 := V;
   begin
      for I in B'Range loop
         B (I) := Stream_Element (X and 16#FF#);
         X := Shift_Right (X, 8);
      end loop;
      Write (File, B);
   end Put;

   procedure Put_Signed (V : Integer; Size : Positive) is
   begin
      Put ((if V < 0 then Unsigned_64'Last - Unsigned_64 (-V) + 1
            else Unsigned_64 (V)), Size);
   end Put_Signed;

   procedure Put (Data : Byte_Array) is
   begin
      for B of Data loop
         Put (Unsigned_64 (B), 1);
      end loop;
   end Put;

   procedure Create (Path : String) is
   begin
      Create (File, Out_File, Path);
      Put (16#A1B2_C3D4#, 4);   --  pcap, microseconds
      Put (2, 2);
      Put (4, 2);
      Put (0, 4);
      Put (0, 4);
      Put (65_535, 4);          --  snap length
      Put (220, 4);             --  LINKTYPE_USB_LINUX_MMAPPED
   end Create;

   --  One usbmon record: the pcap record header, the 64 byte usbmon
   --  header, then the data
   procedure Record_Of
     (Submit   : Boolean;
      Kind     : Transfer_Type;
      Address  : Byte;
      Device   : Device_Address;
      Setup    : Setup_Bytes;
      Has_Set  : Boolean;
      Status   : Integer;
      Length   : Natural;
      Data     : Byte_Array)
   is
      Xfer : constant array (Transfer_Type) of Unsigned_64 :=
        [Isochronous => 0, Interrupt => 1, Control => 2, Bulk => 3];
      Size : constant Unsigned_64 := 64 + Unsigned_64 (Data'Length);
   begin
      Clock := Clock + 125;
      Put (0, 4);
      Put (Unsigned_64 (Clock), 4);
      Put (Size, 4);
      Put (Size, 4);
      Put (URB, 8);
      Put (Character'Pos (if Submit then 'S' else 'C'), 1);
      Put (Xfer (Kind), 1);
      Put (Unsigned_64 (Address), 1);
      Put (Unsigned_64 (Device), 1);
      Put (1, 2);               --  bus 1
      Put ((if Has_Set then 0 else Character'Pos ('-')), 1);
      Put ((if Data'Length > 0 then 0
            elsif (Address and 16#80#) /= 0 then Character'Pos ('<')
            else Character'Pos ('>')), 1);
      Put (0, 8);
      Put (Unsigned_64 (Clock), 4);
      Put_Signed (Status, 4);
      Put (Unsigned_64 (Length), 4);
      Put (Unsigned_64 (Data'Length), 4);
      Put (if Has_Set then Setup else [0 .. 7 => 0]);
      Put (0, 4);               --  interval
      Put (0, 4);               --  start frame
      Put (0, 4);               --  transfer flags
      Put (0, 4);               --  iso descriptors
      Put (Data);
   end Record_Of;

   procedure Control
     (Device  : Device_Address;
      Setup   : Setup_Bytes;
      Data    : Byte_Array;
      Stalled : Boolean)
   is
      To_Host : constant Boolean := (Setup (0) and 16#80#) /= 0;
      Asked   : constant Natural :=
        Natural (Setup (6)) + 256 * Natural (Setup (7));
      EP      : constant Byte := (if To_Host then 16#80# else 0);
      None    : constant Byte_Array (1 .. 0) := [];
   begin
      URB := URB + 16#100#;
      Record_Of (True, Control, EP, Device, Setup, True, -115, Asked,
                 (if To_Host then None else Data));
      Record_Of (False, Control, EP, Device, Setup, False,
                 (if Stalled then -32 else 0),
                 (if Stalled then 0 else Data'Length),
                 (if To_Host and not Stalled then Data else None));
   end Control;

   procedure Packet
     (Device : Device_Address;
      E      : Endpoint;
      Kind   : Transfer_Type;
      Data   : Byte_Array)
   is
      None : constant Byte_Array (1 .. 0) := [];
      Addr : constant Byte := Address_Byte (E);
   begin
      URB := URB + 16#100#;
      if E.Dir = Data_In then
         Record_Of (True, Kind, Addr, Device, [others => 0], False,
                    -115, 64, None);
         Record_Of (False, Kind, Addr, Device, [others => 0], False,
                    0, Data'Length, Data);
      else
         Record_Of (True, Kind, Addr, Device, [others => 0], False,
                    -115, Data'Length, Data);
         Record_Of (False, Kind, Addr, Device, [others => 0], False,
                    0, Data'Length, None);
      end if;
   end Packet;

   procedure Close is
   begin
      Close (File);
   end Close;
end USB_Capture;
