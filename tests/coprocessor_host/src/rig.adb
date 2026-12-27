--  SPDX-License-Identifier: Apache-2.0
with Keel.GPIO;

package body Rig is
   procedure Sync_Ready is
   begin
      Pins.Drive (1, (if Coprocessor_Model.Data_Ready
                      then Keel.GPIO.High else Keel.GPIO.Low));
   end Sync_Ready;
end Rig;
