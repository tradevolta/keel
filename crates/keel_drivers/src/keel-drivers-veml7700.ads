--  SPDX-License-Identifier: Apache-2.0
--  Keel.Drivers.VEML7700: Vishay's ambient light sensor (datasheet
--  rev. 1.8, document 84286; application note 84323). It counts
--  light in a 16-bit register. How much light a count is depends on
--  the gain and the integration time, and no one setting covers a
--  dark room and a sunny window, so the driver searches for one as
--  the application note's flow chart does (Fig. 23): start at gain
--  1/8 and 100 ms, raise the gain and then the time while the count
--  is 100 or less, shorten the time while it is over 10 000.
with Keel.Bus.I2C; use Keel.Bus.I2C;

package Keel.Drivers.VEML7700
  with Pure, SPARK_Mode
is
   --  The only address (datasheet, page 1)
   Default_Address : constant Device_Address := 16#10#;

   --  Command codes: 16-bit registers, low byte first (Table 1)
   Reg_Conf : constant Byte := 16#00#;   --  ALS_CONF_0
   Reg_ALS  : constant Byte := 16#04#;
   Reg_Id   : constant Byte := 16#07#;   --  low byte 0x81 (Table 8)
   Device_Id : constant Byte := 16#81#;

   --  The flow chart's steps: G 1 .. 4 is gain 1/8, 1/4, 1, 2;
   --  IT -2 .. 3 is 25, 50, 100, 200, 400, 800 ms
   subtype Gain_Step is Integer range 1 .. 4;
   subtype Time_Step is Integer range -2 .. 3;
   type Setting is record
      G  : Gain_Step := 1;
      IT : Time_Step := 0;
   end record;
   First : constant Setting := (G => 1, IT => 0);

   --  ALS_CONF_0 for a setting: ALS_GAIN in bits 12:11, ALS_IT in
   --  9:6, ALS_SD in bit 0 (Table 1)
   Gain_Code : constant array (Gain_Step) of Natural :=
     [2#10#, 2#11#, 2#00#, 2#01#];
   Time_Code : constant array (Time_Step) of Natural :=
     [2#1100#, 2#1000#, 2#0000#, 2#0001#, 2#0010#, 2#0011#];
   function Config (S : Setting; Shut_Down : Boolean) return Natural is
     (Gain_Code (S.G) * 2**11 + Time_Code (S.IT) * 2**6
      + (if Shut_Down then 1 else 0))
     with Post => Config'Result < 2**16;

   Integration_Ms : constant array (Time_Step) of Positive :=
     [25, 50, 100, 200, 400, 800];

   --  Light per count in units of 0.0001 lx: 0.0042 lx at gain 2 and
   --  800 ms, and as many times that as the gain and the time are
   --  smaller (application note, "Resolution and Maximum Detection
   --  Range")
   Gain_Factor : constant array (Gain_Step) of Positive :=
     [16, 8, 2, 1];
   Time_Factor : constant array (Time_Step) of Positive :=
     [32, 16, 8, 4, 2, 1];
   function Resolution (S : Setting) return Positive is
     (42 * Gain_Factor (S.G) * Time_Factor (S.IT))
     with Post => Resolution'Result in 42 .. 21_504;

   subtype Count is Natural range 0 .. 65_535;

   --  What the flow chart does next with a count
   type Decision is (Measure_Again, Use_It);
   procedure Next
     (S : in out Setting; Counts : Count; D : out Decision)
     with Post =>
       (if D = Measure_Again then
          (S.G > S'Old.G and then S.IT = S'Old.IT)
          or else (S.G = 4 and then S.IT = S'Old.IT + 1)
          or else (Counts > 10_000 and then S.IT = S'Old.IT - 1
                   and then S.G = S'Old.G)
        else S = S'Old);

   --  The light, in thousandths of a lux, from a count at a setting.
   --  At gains 1/8 and 1/4 and 100 counts or more, the application
   --  note's correction polynomial (Fig. 9, Fig. 23) is applied.
   subtype Milli_Lux is Long_Long_Integer range 0 .. 2**40;
   procedure To_Lux
     (S : Setting; Counts : Count; Lux : out Milli_Lux;
      Valid : out Boolean)
     with Post => (if not Valid then Lux = 0);

   --  The correction for a reading of L thousandths of a lux (Fig. 9)
   --  6.0135E-13 x**4 - 9.3924E-09 x**3 + 8.1488E-05 x**2 + 1.0023 x
   --  for x in lux, worked in thousandths with whole numbers, each
   --  term rounded down
   subtype Linear_Milli_Lux is Long_Long_Integer range 0 .. 2 * 10**8;
   function Corrected (L : Linear_Milli_Lux) return Long_Long_Integer;
end Keel.Drivers.VEML7700;
