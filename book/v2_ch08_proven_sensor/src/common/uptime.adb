--  SPDX-License-Identifier: Apache-2.0
with Board;

package body Uptime
  with SPARK_Mode => Off
is
   function Ms return Natural is (Board.Uptime_Ms);
end Uptime;
