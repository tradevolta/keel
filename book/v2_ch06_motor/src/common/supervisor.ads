--  SPDX-License-Identifier: Apache-2.0
--  Supervisor: the slow half of the program, every 10 ms. It reads
--  the motor's current from the INA219 and sets the duty's bound
--  with Current_Limit, follows the pot when asked, and sends the
--  OLED one page of the step plot a period, a frame every 80 ms.
--  It shares the I2C bus with nothing that runs faster.
with Keel;
with Keel.Drivers;

package Supervisor is
   --  The motor's limit and the trip point, in milliamperes
   Limit_mA : constant := 400;
   Trip_mA : constant := 1_000;

   procedure Initialize
     (Meter : out Keel.Status;
      Screen : out Keel.Drivers.Reading_Status);

   --  Once a period, from the supervisor task
   procedure Supervisor_Job;

   --  The last reading, in milliamperes, and the frames sent
   function Milliamps return Integer;
   function Frames return Natural;
end Supervisor;
