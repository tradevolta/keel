--  SPDX-License-Identifier: Apache-2.0
--  Keel.Bus.I2C on the STM32G4: I2C1 on the NUCLEO-G474RE's Arduino
--  pins, SCL on D15 (PB8) and SDA on D14 (PB9) (UM2505, Table 15),
--  alternate function 4. Polled: the peripheral counts the bytes
--  itself (NBYTES) and sends the STOP (AUTOEND), so the driver only
--  moves data and watches the flags (RM0440 Rev 9, 39.4.9).
with Keel.Time.Bare;

package Keel.Bus.I2C.STM32G4 is
   type Port_Id is (I2C1);

   type Controller (Port : Port_Id) is limited private;

   --  Take PB8 and PB9 as open-drain alternate-function pins, start
   --  I2C1's clock (PCLK1, the reset choice), and set I2C_TIMINGR for
   --  Rate with Keel.Bus.I2C's Solve_ST. Not_Supported: no setting
   --  fits. In_Use: a pin has another owner.
   procedure Open
     (Bus    : in out Controller;
      Rate   : Bus_Rate;
      Result : out Keel.Status)
     with Pre  => Keel.Time.Bare.Is_Started and then not Is_Open (Bus),
          Post => Is_Open (Bus) = (Result = Keel.Ok);

   function Is_Open (Bus : Controller) return Boolean;
   function Timing_Of (Bus : Controller) return ST_Timing
     with Pre => Is_Open (Bus);

   Stretch_Allowance_Us : constant := 25_000;

   procedure Write
     (Bus  : in out Controller;
      To   : Device_Address;
      Data : Byte_Array;
      Stat : out Status)
     with Pre => Is_Open (Bus) and then Data'Length in 1 .. Max_Transfer;
   procedure Read
     (Bus  : in out Controller;
      From : Device_Address;
      Data : out Byte_Array;
      Stat : out Status)
     with Pre => Is_Open (Bus) and then Data'Length in 1 .. Max_Transfer;
   procedure Write_Read
     (Bus     : in out Controller;
      To      : Device_Address;
      Command : Byte_Array;
      Data    : out Byte_Array;
      Stat    : out Status)
     with Pre => Is_Open (Bus)
                 and then Command'Length in 1 .. Max_Transfer
                 and then Data'Length in 1 .. Max_Transfer;

   --  The bus clear, with PB8 and PB9 as open-drain GPIO outputs
   procedure Recover
     (Bus    : in out Controller;
      Result : out Clear_Result;
      Clocks : out Natural)
     with Pre => Is_Open (Bus);
private
   type Controller (Port : Port_Id) is limited null record;
end Keel.Bus.I2C.STM32G4;
