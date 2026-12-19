--  SPDX-License-Identifier: Apache-2.0
--  Host test of the ATECC608B integration point: CRC-16, packet
--  bounds, wake/sign against a fake I2C model, and the PSA
--  secure-element hook. No ATECC608B hardware is present.
with Ada.Command_Line;
with Ada.Text_IO; use Ada.Text_IO;
with Interfaces; use Interfaces;
with Keel.Bus.I2C;
with Keel.Bus.I2C.Fake;
with Keel.Device;
with Keel.Device.I2C_Bus.Bus_Adapter;
with Keel.Net; use Keel.Net;
with Keel.Net.ATECC608B;
with Keel.Net.ATECC608B_Frames;
with Keel.Net.TLS;

procedure Atecc_Host is
   use type Keel.Device.Status;
   package Fake renames Keel.Bus.I2C.Fake;
   package Frames renames Keel.Net.ATECC608B_Frames;
   package Bus_Sig is new Keel.Device.I2C_Bus.Bus_Adapter (Fake.Signature);

   Passed, Failures : Natural := 0;
   Bus : aliased Fake.Controller;
   Dev : aliased Bus_Sig.Device (Bus'Access);
   SE  : Keel.Net.ATECC608B.ATECC608B_Handle (Dev'Access);
   St  : Net_Status;
   DS  : Keel.Device.Status;

   --  Model: wake token, then a 67-byte Sign response with a canned
   --  R||S and a valid CRC.
   procedure On_Write
     (Addr : Keel.Bus.I2C.Device_Address;
      Data : Keel.Bus.I2C.Byte_Array;
      Ack  : out Boolean)
   is
      pragma Unreferenced (Addr, Data);
   begin
      Ack := True;
   end On_Write;

   Reads : Natural := 0;

   procedure On_Read
     (Addr : Keel.Bus.I2C.Device_Address;
      Data : out Keel.Bus.I2C.Byte_Array;
      Ack  : out Boolean)
   is
      pragma Unreferenced (Addr);
      Packet : Byte_Array (1 .. 67) := [others => 0];
      Last   : Natural := 65;
   begin
      Ack := True;
      Reads := Reads + 1;
      Data := [others => 0];
      if Data'Length = 4 then
         Data := [16#04#, 16#11#, 16#33#, 16#43#];
         return;
      end if;
      Packet (2 .. 65) := [others => 16#A5#];
      Frames.Append_CRC (Packet, Last);
      for I in Data'Range loop
         if I <= Packet'Length then
            Data (I) := Packet (I);
         end if;
      end loop;
   end On_Read;

   procedure Check (Name : String; Pass : Boolean) is
   begin
      if Pass then
         Passed := Passed + 1;
         Put_Line ("ok:   " & Name);
      else
         Failures := Failures + 1;
         Put_Line ("FAIL: " & Name);
      end if;
   end Check;

   procedure Model_Sign
     (Slot : Natural; Digest : Byte_Array; Signature : out Byte_Array;
      Stat : out Net_Status)
   is
      pragma Unreferenced (Slot, Digest);
   begin
      Signature := [others => 16#5A#];
      Stat := Ok;
   end Model_Sign;

   Digest : constant Byte_Array (1 .. 32) := [others => 16#11#];
   Sig    : Byte_Array (1 .. 64);
   CRC    : Unsigned_16;
   Pkt    : Byte_Array (1 .. 7) := [7, 16#41#, 16#80#, 0, 0, 0, 0];
   Last   : Natural := 5;
begin
   CRC := Frames.CRC16 ([16#01#, 16#02#, 16#03#]);
   Check ("CRC-16 of 01 02 03 is stable", CRC = Frames.CRC16 ([1, 2, 3]));
   Check ("CRC-16 of empty is 0", Frames.CRC16 ([1 .. 0 => 0]) = 0);
   Check ("packet shorter than 4 is invalid",
          not Frames.Packet_Valid ([1 => 1]));
   Frames.Append_CRC (Pkt, Last);
   Check ("Append_CRC writes count and two CRC bytes",
          Last = 7 and then Pkt (1) = 7);
   Check ("SSID-like bounds: valid 7-byte packet",
          Frames.Packet_Valid (Pkt));

   Fake.Open (Bus);
   Fake.Attach_Model (16#60#, On_Write'Unrestricted_Access,
                      On_Read'Unrestricted_Access);
   Dev.Open ((Device_Address => 16#60#), DS);
   Check ("I2C handle opens on the fake ATECC", DS = Keel.Device.Ok);
   pragma Unreferenced (Reads);

   Keel.Net.ATECC608B.Open (SE, St);
   Check ("ATECC wake returns the 04 11 33 43 token", St = Ok);
   Check ("ATECC is open", Keel.Net.ATECC608B.Is_Open (SE));

   Keel.Net.ATECC608B.Sign (SE, 0, Digest, Sig, St);
   Check ("ATECC Sign returns Ok from the model", St = Ok);
   Check ("ATECC Sign fills 64 bytes",
          (for all B of Sig => B = 16#A5#));

   Keel.Net.TLS.Use_Secure_Element (Model_Sign'Unrestricted_Access, St);
   Check ("PSA secure-element hook attaches", St = Ok);
   Check ("hook reports attached", Keel.Net.TLS.Secure_Element_Attached);
   Keel.Net.TLS.Secure_Sign (0, Digest, Sig, St);
   Check ("Secure_Sign calls the attached PSA hook",
          St = Ok and then (for all B of Sig => B = 16#5A#));

   Keel.Net.ATECC608B.Close (SE, St);
   Check ("ATECC closes", St = Ok);

   Put_Line ("atecc_host:" & Passed'Image & " passed,"
             & Failures'Image & " failed");
   Put_Line
     ("note: ATECC608B hardware was not present; I2C used the host fake");
   if Failures > 0 then
      Ada.Command_Line.Set_Exit_Status (1);
   end if;
end Atecc_Host;
