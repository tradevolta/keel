--  Check number Done (R) + 1: "ok" if Passed, "not ok" if not
procedure Check (R : in out Run; Passed : Boolean; Name : String)
  with Pre => Done (R) < Max_Checks and then Name'Length <= 60
               and then Failed (R) <= Done (R),
       Post => Done (R) = Done (R'Old) + 1
               and then Planned (R) = Planned (R'Old)
               and then Failed (R) =
                 Failed (R'Old) + (if Passed then 0 else 1)
               and then Failed (R) <= Done (R);
