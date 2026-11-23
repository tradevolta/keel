--  SPDX-License-Identifier: Apache-2.0
--  The bus clear of UM10204, 3.1.16. A target that was sending when
--  the controller stopped (a reset, a glitch on SCL) still waits for
--  the clocks of its byte, and holds SDA low for every 0 it has left
--  to send. Nine clocks are always enough to finish a byte and its
--  acknowledge bit; the target releases SDA after the last, and a
--  STOP then leaves the bus idle.
generic
   --  The chip driver lends the pins: Pull_SCL and Pull_SDA drive a
   --  line low (True) or let it float high (False), as an open-drain
   --  output does; SCL_High and SDA_High read the lines; Wait_Half
   --  waits half an SCL period. Clocks is how many clocks were sent.
   with procedure Pull_SCL (Low : Boolean);
   with procedure Pull_SDA (Low : Boolean);
   with function SCL_High return Boolean;
   with function SDA_High return Boolean;
   with procedure Wait_Half;
procedure Keel.Bus.I2C.Clear
  (Result : out Clear_Result; Clocks : out Natural)
  with SPARK_Mode,
       Post => Clocks <= 9
               and then (if Result = Was_Idle then Clocks = 0)
               and then (if Result = SDA_Stuck then Clocks = 9);
