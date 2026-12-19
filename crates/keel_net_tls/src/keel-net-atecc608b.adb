--  SPDX-License-Identifier: Apache-2.0
with Keel.Device;
with Keel.Net.ATECC608B_Frames;
with Interfaces; use Interfaces;

package body Keel.Net.ATECC608B is
   package Frames renames Keel.Net.ATECC608B_Frames;
   package I2C renames Keel.Device.I2C_Bus;
   use type Keel.Device.Status;

   Wake_Token : constant Byte_Array := [16#04#, 16#11#, 16#33#, 16#43#];

   function To_I2C (Data : Byte_Array) return I2C.Byte_Array is
      R : I2C.Byte_Array (1 .. Data'Length);
   begin
      for I in R'Range loop
         R (I) := Data (Data'First + I - 1);
      end loop;
      return R;
   end To_I2C;

   procedure From_I2C (Src : I2C.Byte_Array; Data : out Byte_Array) is
   begin
      for I in Data'Range loop
         Data (I) := Src (Src'First + Integer (I - Data'First));
      end loop;
   end From_I2C;

   procedure Xfer_Write
     (D : in out ATECC608B_Handle; Data : Byte_Array; Stat : out Net_Status)
   is
      DS : Keel.Device.Status;
   begin
      D.Bus.Write (To_I2C (Data), DS);
      Stat := To_Net_Status (DS);
   end Xfer_Write;

   procedure Xfer_Read
     (D : in out ATECC608B_Handle; Data : out Byte_Array; Stat : out Net_Status)
   is
      DS : Keel.Device.Status;
      Buf : I2C.Byte_Array (1 .. Data'Length);
   begin
      D.Bus.Read (Buf, DS);
      From_I2C (Buf, Data);
      Stat := To_Net_Status (DS);
   end Xfer_Read;

   procedure Open (D : in out ATECC608B_Handle; Stat : out Net_Status) is
      Token : Byte_Array (1 .. 4);
      Wake  : constant Byte_Array := [1 => 16#00#];
   begin
      if D.Opened then
         Stat := In_Use;
         return;
      elsif not D.Bus.Is_Open then
         Stat := Not_Open;
         return;
      end if;
      Xfer_Write (D, Wake, Stat);
      if Stat /= Ok then
         return;
      end if;
      Xfer_Read (D, Token, Stat);
      if Stat /= Ok then
         return;
      end if;
      if Token /= Wake_Token then
         Stat := Io_Error;
         return;
      end if;
      D.Opened := True;
      Stat := Ok;
   end Open;

   procedure Close (D : in out ATECC608B_Handle; Stat : out Net_Status) is
      Idle : constant Byte_Array := [1 => 16#02#];
   begin
      if not D.Opened then
         Stat := Not_Open;
         return;
      end if;
      Xfer_Write (D, Idle, Stat);
      D.Opened := False;
   end Close;

   function Is_Open (D : ATECC608B_Handle) return Boolean is (D.Opened);

   procedure Sign
     (D         : in out ATECC608B_Handle;
      Slot      : Natural;
      Digest    : Byte_Array;
      Signature : out Byte_Array;
      Stat      : out Net_Status)
   is
      Packet : Byte_Array (1 .. 40) := [others => 0];
      Last   : Natural := 7;
      Resp   : Byte_Array (1 .. 67) := [others => 0];
      Cmd    : Byte_Array (1 .. 40);
   begin
      Signature := [others => 0];
      if not D.Opened then
         Stat := Not_Open;
         return;
      elsif Slot > 15 then
         Stat := Invalid_Config;
         return;
      end if;
      Packet (1) := 0;
      Packet (2) := 16#41#;
      Packet (3) := 16#80#;
      Packet (4) := Byte (Slot);
      Packet (5) := 0;
      Packet (6 .. 37) := Digest;
      Last := 37;
      Frames.Append_CRC (Packet, Last);
      Cmd (1) := 16#03#;
      Cmd (2 .. Last + 1) := Packet (1 .. Last);
      Xfer_Write (D, Cmd (1 .. Last + 1), Stat);
      if Stat /= Ok then
         return;
      end if;
      for Attempt in 1 .. 50 loop
         Xfer_Read (D, Resp, Stat);
         exit when Stat = Ok and then Resp (1) = 67;
      end loop;
      if Stat /= Ok or else Resp (1) /= 67 then
         Stat := Io_Error;
         return;
      end if;
      if not Frames.Packet_Valid (Resp (1 .. 67)) then
         Stat := Protocol_Error;
         return;
      end if;
      Signature := Resp (2 .. 65);
      Stat := Ok;
   end Sign;
end Keel.Net.ATECC608B;
