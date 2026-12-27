--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net.Provisioning (experimental): a Wi-Fi provisioning state
--  machine (docs/design/iot-networking.md sections 10 and 14), in
--  SPARK and proved. Credentials stay in the machine's own buffers
--  and are never copied into a log string by this package.
package Keel.Net.Provisioning
  with SPARK_Mode
is
   Max_SSID : constant := 32;
   Max_Key  : constant := 64;

   type Prov_State is
     (Idle, Credentials_Set, Connecting, Connected, Failed);

   type Machine is private;

   function Valid (M : Machine) return Boolean;
   function State_Of (M : Machine) return Prov_State;
   function SSID_Length_Of (M : Machine) return Natural
     with Pre  => Valid (M),
          Post => SSID_Length_Of'Result <= Max_SSID;

   procedure Reset (M : out Machine)
     with Post => Valid (M) and then State_Of (M) = Idle;

   --  Invalid_Config: SSID empty or too long, or key not empty and
   --  not 8 .. 64 bytes
   procedure Set_Credentials
     (M : in out Machine; SSID, Key : Byte_Array; Stat : out Net_Status)
     with Pre  => Valid (M),
          Post => Valid (M);

   procedure Start_Connect (M : in out Machine; Stat : out Net_Status)
     with Pre  => Valid (M),
          Post => Valid (M);

   procedure On_Connected (M : in out Machine)
     with Pre  => Valid (M),
          Post => Valid (M);

   procedure On_Failed (M : in out Machine)
     with Pre  => Valid (M),
          Post => Valid (M);

   --  Copy the SSID out; the key is never returned
   procedure SSID_Of
     (M : Machine; Into : out Byte_Array; Length : out Natural)
     with Pre  => Valid (M),
          Post => Length <= Max_SSID and then Length <= Into'Length;

private
   type SSID_Buf is array (1 .. Max_SSID) of Byte;
   type Key_Buf is array (1 .. Max_Key) of Byte;

   type Machine is record
      State    : Prov_State := Idle;
      SSID     : SSID_Buf := [others => 0];
      SSID_Len : Natural := 0;
      Key      : Key_Buf := [others => 0];
      Key_Len  : Natural := 0;
   end record;

   function Valid (M : Machine) return Boolean is
     (M.SSID_Len <= Max_SSID and then M.Key_Len <= Max_Key);
   function State_Of (M : Machine) return Prov_State is (M.State);
   function SSID_Length_Of (M : Machine) return Natural is (M.SSID_Len);
end Keel.Net.Provisioning;
