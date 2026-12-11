--  Do whatever is due. A reading goes in the queue, or is
--  dropped and counted if the queue is full.
procedure Step
  (S : in out State;
   Port : in out Bus.Controller;
   Q : in out Rings.Ring)
  with Post =>
    --  One reading at most, and it is counted exactly once
    (if Pushed (S) = Pushed (S)'Old + 1 then
       Rings.Length (Q) = Rings.Length (Q)'Old + 1
       and then Dropped (S) = Dropped (S)'Old
       and then Rejected (S) = Rejected (S)'Old
     elsif Dropped (S) = Dropped (S)'Old + 1 then
       Rings.Is_Full (Q)'Old
       and then Rings.Length (Q) = Rings.Length (Q)'Old
       and then Pushed (S) = Pushed (S)'Old
     else
       Rings.Length (Q) = Rings.Length (Q)'Old
       and then Pushed (S) = Pushed (S)'Old
       and then Dropped (S) = Dropped (S)'Old)
    --  Whatever was queued is still there, in order
    and then (for all I in 1 .. Rings.Length (Q)'Old =>
                Rings.Contents (Q).Items (I)
                = Rings.Contents (Q)'Old.Items (I))
    --  The counters only go up, by one at a time
    and then Rejected (S) - Rejected (S)'Old <= 1
    and then Restarts (S) - Restarts (S)'Old <= 1;
