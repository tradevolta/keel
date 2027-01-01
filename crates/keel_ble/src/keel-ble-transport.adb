--  SPDX-License-Identifier: Apache-2.0
package body Keel.BLE.Transport is
   function Is_Open (T : Transport_Handle'Class) return Boolean is
     (T.Opened);

   procedure Mark_Open
     (T : in out Transport_Handle'Class; Value : Boolean)
   is
   begin
      T.Opened := Value;
   end Mark_Open;

   function Open_Flag (T : Transport_Handle'Class) return Boolean is
     (T.Opened);
end Keel.BLE.Transport;
