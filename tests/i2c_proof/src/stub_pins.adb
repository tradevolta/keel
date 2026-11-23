--  SPDX-License-Identifier: Apache-2.0
package body Stub_Pins
  with SPARK_Mode
is
   procedure Pull_SCL (Low : Boolean) is
   begin
      if SCL = Low then
         Edges := Edges + 1;
      end if;
      SCL := not Low;
   end Pull_SCL;

   procedure Pull_SDA (Low : Boolean) is
   begin
      if SDA = Low then
         Edges := Edges + 1;
      end if;
      SDA := not Low;
   end Pull_SDA;

   procedure Wait_Half is null;
end Stub_Pins;
