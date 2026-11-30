Epoch        : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
Epoch_Micros : constant Long_Long_Integer := Micros_Of (Epoch);

function Clock return Keel.Time.Time is
  (Keel.Time.Time
     (Long_Long_Integer'Min
        (Micros_Of (Ada.Real_Time.Clock) - Epoch_Micros,
         Long_Long_Integer (Max_Clock))));

function To_Real_Time (T : Keel.Time.Time) return Ada.Real_Time.Time is
   Micros : constant Long_Long_Integer := Long_Long_Integer (T);
begin
   return Epoch
     + Ada.Real_Time.Seconds (Integer (Micros / 1_000_000))
     + Ada.Real_Time.Microseconds (Integer (Micros mod 1_000_000));
end To_Real_Time;

procedure Wait_Until (Deadline : Keel.Time.Time) is
begin
   delay until To_Real_Time (Deadline);
end Wait_Until;
