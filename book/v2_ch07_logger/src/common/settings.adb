--  SPDX-License-Identifier: Apache-2.0
with Console_Shell;
with Interfaces; use type Interfaces.Unsigned_32;
with Flash_Region;
with Keel.FS; use Keel.FS;
with Keel.FS.KV;
with Text; use Text;

package body Settings is
   package KV is new Keel.FS.KV (Flash_Region.Signature);
   Store : KV.Store;

   function Bytes (S : String) return Byte_Array is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for I in R'Range loop
         R (I) := Character'Pos (S (S'First + I));
      end loop;
      return R;
   end Bytes;

   procedure Mount (Stat : out Result) is
   begin
      if not KV.Geometry_OK or else not Flash_Region.Usable then
         Stat := Unsupported;
         return;
      end if;
      KV.Mount (Store, Stat);
   end Mount;

   function Mounted return Boolean is (KV.Is_Mounted (Store));

   function Get (Key : String; Default : Natural) return Natural is
      V : KV.Value_Buffer;
      L : Natural;
      S : Result;
      N : Natural := 0;
   begin
      if not Mounted then
         return Default;
      end if;
      KV.Get (Store, Key, V, L, S);
      if S /= Ok or else L not in 1 .. 9 then
         return Default;
      end if;
      for B of V (0 .. L - 1) loop
         if B not in 48 .. 57 then
            return Default;
         end if;
         N := N * 10 + Natural (B) - 48;
      end loop;
      return N;
   end Get;

   procedure Put (Key : String; Value : Natural; Stat : out Result) is
   begin
      if not Mounted then
         Stat := Device_Error;
         return;
      end if;
      KV.Put (Store, Key, Bytes (Image (Value)), Stat);
   end Put;

   procedure Remove (Key : String; Stat : out Result) is
   begin
      if not Mounted then
         Stat := Device_Error;
         return;
      end if;
      KV.Delete (Store, Key, Stat);
   end Remove;

   procedure Show is
      procedure Visit (Key : String; Value : Byte_Array) is
         S : String (1 .. Value'Length);
      begin
         for I in S'Range loop
            S (I) := Character'Val (Value (Value'First + I - 1));
         end loop;
         Console_Shell.Put_Line (Key & " = " & S);
      end Visit;
      procedure Each is new KV.Iterate (Visit);
   begin
      if Mounted then
         Each (Store);
      end if;
   end Show;

   function Summary return String is
     (if not Mounted then "not mounted"
      else Image (KV.Used (Store)) & " of " & Image (KV.Capacity)
           & " bytes used in sector " & Image (KV.Active_Sector (Store))
           & ", generation "
           & Image (Natural (KV.Generation (Store) mod 2**30))
           & ", torn records " & Image (KV.Torn_Records (Store)));
end Settings;
