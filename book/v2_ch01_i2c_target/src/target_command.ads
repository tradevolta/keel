--  SPDX-License-Identifier: Apache-2.0
--  The target's register file and its "target" command
with Keel.Bus.I2C;

package Target_Command is
   Own_Address : constant Keel.Bus.I2C.Device_Address := 16#30#;

   --  The fixed registers, the target on I2C0, and the command
   procedure Start;

   --  Copy the uptime into 0x10 to 0x13 when it changes
   procedure Update;
end Target_Command;
