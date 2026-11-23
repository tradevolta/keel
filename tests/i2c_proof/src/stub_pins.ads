--  SPDX-License-Identifier: Apache-2.0
--  Two lines that remember what they were told and count their
--  edges, for the bus clear's proof
package Stub_Pins
  with SPARK_Mode
is
   type Count is mod 2**32;
   SCL, SDA : Boolean := True;
   Edges    : Count := 0;
   procedure Pull_SCL (Low : Boolean)
     with Global => (In_Out => (SCL, Edges));
   procedure Pull_SDA (Low : Boolean)
     with Global => (In_Out => (SDA, Edges));
   function SCL_High return Boolean is (SCL) with Global => SCL;
   function SDA_High return Boolean is (SDA) with Global => SDA;
   procedure Wait_Half with Global => null;
end Stub_Pins;
