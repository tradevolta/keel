--  SPDX-License-Identifier: Apache-2.0
--  A clock for the proof project to compile; the book's project uses
--  Board.Uptime_Ms. GNATprove never looks inside.
package body Uptime
  with SPARK_Mode => Off
is
   function Ms return Natural is (0);
end Uptime;
