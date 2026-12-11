--  SPDX-License-Identifier: Apache-2.0
--  Root of the Keel framework: the version and the status type that
--  every HAL operation reports through.
package Keel
  with Pure, SPARK_Mode, No_Elaboration_Code_All
is
   Version : constant String := "0.8.0-dev";

   --  The result of a HAL operation. HAL code raises no exceptions:
   --  a call that can fail has a Stat : out Status parameter.
   --  Ok: it worked.
   --  In_Use: the resource already has an owner.
   --  Not_Supported: this chip cannot do what was asked.
   --  Timeout: the hardware did not report ready in time.
   --  Later chapters add the bus results.
   --  Not_Open: the caller used a line that was not opened.
   --  Invalid_Config: the request is malformed or out of range.
   --  Io_Error: the provider failed below the HAL contract.
   type Status is
     (Ok,
      In_Use,
      Not_Open,
      Not_Supported,
      Invalid_Config,
      Timeout,
      Io_Error);
end Keel;
