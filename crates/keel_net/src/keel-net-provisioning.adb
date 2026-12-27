--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.Provisioning
  with SPARK_Mode
is
   procedure Reset (M : out Machine) is
   begin
      M := (State => Idle, SSID => [others => 0], SSID_Len => 0,
            Key => [others => 0], Key_Len => 0);
   end Reset;

   procedure Set_Credentials
     (M : in out Machine; SSID, Key : Byte_Array; Stat : out Net_Status)
   is
   begin
      if SSID'Length not in 1 .. Max_SSID
        or else (Key'Length /= 0 and then Key'Length not in 8 .. Max_Key)
      then
         Stat := Invalid_Config;
         return;
      end if;
      M.SSID := [others => 0];
      M.Key := [others => 0];
      for I in 0 .. SSID'Length - 1 loop
         M.SSID (1 + I) := SSID (SSID'First + I);
      end loop;
      M.SSID_Len := SSID'Length;
      for I in 0 .. Key'Length - 1 loop
         M.Key (1 + I) := Key (Key'First + I);
      end loop;
      M.Key_Len := Key'Length;
      M.State := Credentials_Set;
      Stat := Ok;
   end Set_Credentials;

   procedure Start_Connect (M : in out Machine; Stat : out Net_Status) is
   begin
      if M.State /= Credentials_Set and then M.State /= Failed then
         Stat := Not_Ready;
         return;
      end if;
      M.State := Connecting;
      Stat := Ok;
   end Start_Connect;

   procedure On_Connected (M : in out Machine) is
   begin
      if M.State = Connecting then
         M.State := Connected;
      end if;
   end On_Connected;

   procedure On_Failed (M : in out Machine) is
   begin
      if M.State = Connecting then
         M.State := Failed;
      end if;
   end On_Failed;

   procedure SSID_Of
     (M : Machine; Into : out Byte_Array; Length : out Natural) is
      N : constant Natural := Natural'Min (Into'Length, M.SSID_Len);
   begin
      Into := [others => 0];
      for I in 0 .. N - 1 loop
         Into (Into'First + I) := M.SSID (1 + I);
      end loop;
      Length := N;
   end SSID_Of;
end Keel.Net.Provisioning;
