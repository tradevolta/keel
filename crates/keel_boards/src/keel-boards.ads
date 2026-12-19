--  SPDX-License-Identifier: Apache-2.0
--  Keel.Boards: what a board description is made of. A board package
--  (Keel.Boards.Pico_2_W, Keel.Boards.Nucleo_G474RE) names the board,
--  the pins the book wires on it, and what the board can do. Pins are
--  numbers here, not a chip's pin type, so a description builds for
--  any target and for the host.
package Keel.Boards
  with Pure, SPARK_Mode
is
   --  An RP2350 GPIO number, GP0 to GP29 on the RP2350A
   type RP_Pin is range 0 .. 29;

   --  An STM32G4 pin: its port letter and its number in the port
   type ST_Port is (A, B, C, D, E, F, G);
   type ST_Pin_Number is range 0 .. 15;
   type ST_Pin is record
      Port   : ST_Port;
      Number : ST_Pin_Number;
   end record;

   --  Features a board may or may not have
   type Feature is (PIO, WiFi, BLE);

   --  The feature's name, for messages
   function Name_Of (F : Feature) return String is
     (case F is
         when PIO  => "PIO",
         when WiFi => "Wi-Fi",
         when BLE  => "Bluetooth LE");
end Keel.Boards;
