procedure Sample_Job is
   Slot : constant Buffer.Element_Access := Buffer.Claim;
   Swapped : Boolean;
begin
   Count := Count + 1;
   Slot.all := (Seq   => Count,
                At_Ms => Natural (Keel.Time.Jorvik.Clock / 1_000),
                others => <>);
   Sensors.Read (Slot.all);
   Buffer.Publish (Swapped);
end Sample_Job;
