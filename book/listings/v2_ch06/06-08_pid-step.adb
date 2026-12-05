procedure Step
  (C : in out Controller;
   G : Gains;
   Set : Signal;
   Now : Signal;
   Max : Limit;
   Output : out Wide)
is
   Sum : constant Wide := Trial (C, G, Set, Now);
   D : constant Wide := D_Term (G, C, Now);
   --  Hold the integral while the output is pinned and the
   --  error pushes it further; then keep it inside the bound,
   --  which may have shrunk since the last step
   I : constant Wide :=
     (if Winding_Up (Sum, Set - Now, Max) then C.I
      else C.I + I_Step (G, Set, Now));
begin
   C.I := Clamp (I, Max * Unity);
   C.Last := Now;
   Output :=
     Clamp (Rounded (P_Term (G, Set, Now) + C.I + D, Unity), Max);
end Step;
