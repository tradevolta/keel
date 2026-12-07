--  SPDX-License-Identifier: Apache-2.0
with Host_Clock;

package body Uptime
  with SPARK_Mode => Off
is
   function Ms return Natural is (Host_Clock.Now);
end Uptime;
