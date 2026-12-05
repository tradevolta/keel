--  SPDX-License-Identifier: Apache-2.0
--  Keel.Control.PID: a PID controller in fixed point. The gains are
--  whole numbers of 1/4096 and act once a period. The output stays
--  inside a bound the caller may change at every step, and so does
--  the integral, which also stops growing while the output is held
--  at the bound (anti-windup). The derivative acts on the
--  measurement, not on the error, so that a step of the setpoint
--  does not kick the output.
package Keel.Control.PID
  with Pure, SPARK_Mode
is
   --  Gains count in 1/Unity: Kp = 1.5 is 6_144
   Unity : constant := 4_096;
   subtype Gain is Wide range 0 .. 2**20;

   type Gains is record
      Kp, Ki, Kd : Gain := 0;
   end record;

   --  Setpoints and measurements, in the application's unit
   subtype Signal is Wide range -2**20 .. 2**20;

   --  The output's bound, in the actuator's unit
   subtype Limit is Wide range 0 .. 2**16;

   type Controller is private;

   --  The integral term, in the output's unit times Unity
   function Integral (C : Controller) return Wide;
   function Last_Measured (C : Controller) return Signal;

   --  No history: no integral, and the derivative starts from
   --  Measured
   function Start (Measured : Signal) return Controller
     with Post => Integral (Start'Result) = 0
                  and then Last_Measured (Start'Result) = Measured;

   --  The terms, in the output's unit times Unity
   function P_Term (G : Gains; Set, Now : Signal) return Wide is
     (G.Kp * (Set - Now));
   function I_Step (G : Gains; Set, Now : Signal) return Wide is
     (G.Ki * (Set - Now));
   function D_Term (G : Gains; C : Controller; Now : Signal)
     return Wide is
     (G.Kd * (Last_Measured (C) - Now));

   --  The sum if this step's error were integrated
   function Trial (C : Controller; G : Gains; Set, Now : Signal)
     return Wide is
     (P_Term (G, Set, Now) + Integral (C) + I_Step (G, Set, Now)
      + D_Term (G, C, Now));

   --  Integrating Error would push a sum that is already past the
   --  bound further past it
   function Winding_Up (Sum : Wide; Error : Wide; Max : Limit)
     return Boolean is
     ((Sum > Max * Unity and then Error > 0)
      or else (Sum < -(Max * Unity) and then Error < 0));

   --  One period: Set is the setpoint, Now the measurement
   procedure Step
     (C : in out Controller;
      G : Gains;
      Set : Signal;
      Now : Signal;
      Max : Limit;
      Output : out Wide)
     with Post =>
       Output in -Max .. Max
       and then Integral (C) in -(Max * Unity) .. Max * Unity
       and then Integral (C)
                = Clamp
                    ((if Winding_Up (Trial (C'Old, G, Set, Now),
                                     Set - Now, Max)
                      then Integral (C'Old)
                      else Integral (C'Old) + I_Step (G, Set, Now)),
                     Max * Unity)
       and then Output
                = Clamp (Rounded (P_Term (G, Set, Now) + Integral (C)
                                  + D_Term (G, C'Old, Now), Unity),
                         Max)
       and then Last_Measured (C) = Now;
private
   type Controller is record
      I : Wide range -2**28 .. 2**28 := 0;
      Last : Signal := 0;
   end record;

   function Integral (C : Controller) return Wide is (C.I);
   function Last_Measured (C : Controller) return Signal is (C.Last);
end Keel.Control.PID;
