--  SPDX-License-Identifier: Apache-2.0
package body Keel.Drivers.TB6612
  with SPARK_Mode
is
   function Disarmed return Channel is ((Is_Armed => False, Now => 0));

   procedure Arm
     (C : in out Channel; Want : Command; Done : out Boolean)
   is
   begin
      Done := C.Is_Armed or else Want = 0;
      C.Is_Armed := Done;
   end Arm;

   procedure Disarm (C : out Channel) is
   begin
      C := (Is_Armed => False, Now => 0);
   end Disarm;

   procedure Decide
     (C : in out Channel;
      Want : Command;
      Full : Full_Scale;
      Max_Step : Full_Scale;
      M : out Mode;
      Duty : out Natural)
   is
   begin
      if C.Is_Armed then
         C.Now := Toward (Clamp (C.Now, Full), Clamp (Want, Full),
                          Max_Step);
         M := Mode_For (C.Now);
         Duty := abs C.Now;
      else
         M := Standby;
         Duty := 0;
      end if;
   end Decide;
end Keel.Drivers.TB6612;
