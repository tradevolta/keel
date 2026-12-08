--  SPDX-License-Identifier: Apache-2.0
--  Keel.IO on the RP2350: adapt the existing Keel.GPIO.RP2350 pin HAL
--  to the runtime controller contract. The pin objects are static:
--  no heap, no allocation, and the HAL's single-owner Claim/Release
--  rules remain in force. This adapter only maps controller pin ids
--  onto GPIO0..GPIO29 and translates the edge set representation.
with Keel.IO;
with Keel.GPIO;
with Keel.GPIO.RP2350;

package Keel.IO.RP2350
  with SPARK_Mode => Off
is
   type Controller is limited new Keel.IO.Controller with private;

   procedure Initialize (C : out Controller);
   function Initialized (C : Controller) return Boolean;

   overriding function Pin_Count (C : Controller) return Natural;

   overriding function Supports
     (C   : Controller;
      Id  : Keel.IO.Pin_Id;
      Cap : Keel.IO.Capability) return Boolean;

   overriding procedure Open_Pin
     (C      : in out Controller;
      Id     : Keel.IO.Pin_Id;
      Config : Keel.IO.Line_Config;
      Stat   : out Keel.Status);

   overriding procedure Close_Pin
     (C    : in out Controller;
      Id   : Keel.IO.Pin_Id;
      Stat : out Keel.Status);

   overriding procedure Write
     (C    : in out Controller;
      Id   : Keel.IO.Pin_Id;
      To   : Keel.GPIO.Level;
      Stat : out Keel.Status);

   overriding procedure Read
     (C     : in out Controller;
      Id    : Keel.IO.Pin_Id;
      Value : out Keel.GPIO.Level;
      Stat  : out Keel.Status);

   overriding procedure Watch
     (C    : in out Controller;
      Id   : Keel.IO.Pin_Id;
      On   : Keel.IO.Edge_Set;
      Stat : out Keel.Status);

   overriding procedure Pending
     (C     : in out Controller;
      Id    : Keel.IO.Pin_Id;
      Edges : out Keel.IO.Edge_Set;
      Stat  : out Keel.Status);

   overriding procedure Acknowledge
     (C    : in out Controller;
      Id   : Keel.IO.Pin_Id;
      On   : Keel.IO.Edge_Set;
      Stat : out Keel.Status);

private
   use Keel.GPIO.RP2350;

   subtype Rp_Pin is Keel.IO.Pin_Id range 0 .. 29;

   --  The HAL's pin objects carry their own id and claimed flag. An
   --  array cannot vary the discriminant, so each GPIO gets a static
   --  aliased object and an access value in a lookup table.
   O0 : aliased Output_Pin (0);
   O1 : aliased Output_Pin (1);
   O2 : aliased Output_Pin (2);
   O3 : aliased Output_Pin (3);
   O4 : aliased Output_Pin (4);
   O5 : aliased Output_Pin (5);
   O6 : aliased Output_Pin (6);
   O7 : aliased Output_Pin (7);
   O8 : aliased Output_Pin (8);
   O9 : aliased Output_Pin (9);
   O10 : aliased Output_Pin (10);
   O11 : aliased Output_Pin (11);
   O12 : aliased Output_Pin (12);
   O13 : aliased Output_Pin (13);
   O14 : aliased Output_Pin (14);
   O15 : aliased Output_Pin (15);
   O16 : aliased Output_Pin (16);
   O17 : aliased Output_Pin (17);
   O18 : aliased Output_Pin (18);
   O19 : aliased Output_Pin (19);
   O20 : aliased Output_Pin (20);
   O21 : aliased Output_Pin (21);
   O22 : aliased Output_Pin (22);
   O23 : aliased Output_Pin (23);
   O24 : aliased Output_Pin (24);
   O25 : aliased Output_Pin (25);
   O26 : aliased Output_Pin (26);
   O27 : aliased Output_Pin (27);
   O28 : aliased Output_Pin (28);
   O29 : aliased Output_Pin (29);

   I0 : aliased Input_Pin (0);
   I1 : aliased Input_Pin (1);
   I2 : aliased Input_Pin (2);
   I3 : aliased Input_Pin (3);
   I4 : aliased Input_Pin (4);
   I5 : aliased Input_Pin (5);
   I6 : aliased Input_Pin (6);
   I7 : aliased Input_Pin (7);
   I8 : aliased Input_Pin (8);
   I9 : aliased Input_Pin (9);
   I10 : aliased Input_Pin (10);
   I11 : aliased Input_Pin (11);
   I12 : aliased Input_Pin (12);
   I13 : aliased Input_Pin (13);
   I14 : aliased Input_Pin (14);
   I15 : aliased Input_Pin (15);
   I16 : aliased Input_Pin (16);
   I17 : aliased Input_Pin (17);
   I18 : aliased Input_Pin (18);
   I19 : aliased Input_Pin (19);
   I20 : aliased Input_Pin (20);
   I21 : aliased Input_Pin (21);
   I22 : aliased Input_Pin (22);
   I23 : aliased Input_Pin (23);
   I24 : aliased Input_Pin (24);
   I25 : aliased Input_Pin (25);
   I26 : aliased Input_Pin (26);
   I27 : aliased Input_Pin (27);
   I28 : aliased Input_Pin (28);
   I29 : aliased Input_Pin (29);

   type Output_Ref is access all Output_Pin;
   type Input_Ref is access all Input_Pin;

   Outputs : constant array (Rp_Pin) of Output_Ref :=
     (
      0 => O0'Access,
      1 => O1'Access,
      2 => O2'Access,
      3 => O3'Access,
      4 => O4'Access,
      5 => O5'Access,
      6 => O6'Access,
      7 => O7'Access,
      8 => O8'Access,
      9 => O9'Access,
      10 => O10'Access,
      11 => O11'Access,
      12 => O12'Access,
      13 => O13'Access,
      14 => O14'Access,
      15 => O15'Access,
      16 => O16'Access,
      17 => O17'Access,
      18 => O18'Access,
      19 => O19'Access,
      20 => O20'Access,
      21 => O21'Access,
      22 => O22'Access,
      23 => O23'Access,
      24 => O24'Access,
      25 => O25'Access,
      26 => O26'Access,
      27 => O27'Access,
      28 => O28'Access,
      29 => O29'Access
     );

   Inputs : constant array (Rp_Pin) of Input_Ref :=
     (
      0 => I0'Access,
      1 => I1'Access,
      2 => I2'Access,
      3 => I3'Access,
      4 => I4'Access,
      5 => I5'Access,
      6 => I6'Access,
      7 => I7'Access,
      8 => I8'Access,
      9 => I9'Access,
      10 => I10'Access,
      11 => I11'Access,
      12 => I12'Access,
      13 => I13'Access,
      14 => I14'Access,
      15 => I15'Access,
      16 => I16'Access,
      17 => I17'Access,
      18 => I18'Access,
      19 => I19'Access,
      20 => I20'Access,
      21 => I21'Access,
      22 => I22'Access,
      23 => I23'Access,
      24 => I24'Access,
      25 => I25'Access,
      26 => I26'Access,
      27 => I27'Access,
      28 => I28'Access,
      29 => I29'Access
     );

   type Slot_State is (Closed, Input_Open, Output_Open);
   type Slot_Array is array (Rp_Pin) of Slot_State;

   type Controller is limited new Keel.IO.Controller with record
      Ready : Boolean := False;
      Slots : Slot_Array := [others => Closed];
   end record;
end Keel.IO.RP2350;
