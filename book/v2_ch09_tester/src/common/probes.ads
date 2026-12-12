--  SPDX-License-Identifier: Apache-2.0
--  The tester's four pins, each with one job. GP2 and GP3 watch the
--  board under test: Count counts GP2's rising edges in a window,
--  Width times GP3's next high pulse. GP4 and GP5 drive it: Drive
--  sets GP4, Pulse gives GP5 a high pulse. Times come from TIMER0's
--  1 MHz count, and the pins are polled, so a measurement is good
--  to about a microsecond and needs edges at least that far apart.
with Keel; use Keel;

package Probes is
   procedure Open (Stat : out Status);

   subtype Window_Ms is Positive range 1 .. 10_000;
   subtype Pulse_Us is Positive range 1 .. 1_000_000;

   --  Rising edges on GP2 during the next Window milliseconds
   function Count (Window : Window_Ms) return Natural;

   --  The width in microseconds of GP3's next high pulse, waiting at
   --  most Window milliseconds for it to start and to end. Found
   --  False: no whole pulse in that time.
   procedure Width
     (Window : Window_Ms; Us : out Natural; Found : out Boolean);

   --  The level on GP2 or GP3
   function Level (Pin : Natural) return Boolean
     with Pre => Pin in 2 .. 3;

   procedure Drive (High : Boolean);
   procedure Pulse (Us : Pulse_Us);
end Probes;
