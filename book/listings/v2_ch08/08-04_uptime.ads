--  SPDX-License-Identifier: Apache-2.0
--  The time, as GNATprove sees it. The clock counts whether or not
--  the program looks, so it is external state: its writer is the
--  hardware, and every read may return something new. The body is
--  the board's (Board.Uptime_Ms); the proof never looks at it.
package Uptime
  with SPARK_Mode,
       Initializes => (Clock),
       Abstract_State => (Clock with External => Async_Writers)
is
   --  Milliseconds since the board started, wrapping after 24.8 days
   function Ms return Natural
     with Volatile_Function, Global => (Input => Clock);
end Uptime;
