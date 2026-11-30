procedure Filter_Job is
   Item : Buffer.Element_Access;
   Got  : Boolean;
   Raw  : Sensors.Sample;
begin
   Buffer.Acquire (Item, Got);
   if not Got then
      return;
   end if;
   Raw := Item.all;
   Buffer.Release;
   if not Raw.Good then
      return;
   end if;
   Step (Temp, Raw.Centi_C);
   Step (Humid, Raw.Centi_RH);
   Step (Press, Raw.Pascals);
   Primed := Primed + 1;
   Newest.Put
     ((Seq      => Raw.Seq,
       Centi_C  => Keel.Filter.Value (Temp.Smooth),
       Centi_RH => Natural'Max (0, Keel.Filter.Value (Humid.Smooth)),
       Pascals  => Natural'Max (0, Keel.Filter.Value (Press.Smooth)),
       Spikes   => Spike_N));
   Jobs := Jobs + 1;
   if Jobs mod Shown_Every = 0 and then Pipeline_Display.Is_Ready then
      declare
         F : constant Filtered := Newest.Get;
      begin
         Screen.Centi_C := F.Centi_C;
         Screen.Centi_RH := F.Centi_RH;
         Screen.Pascals := F.Pascals;
         Screen.Seq := F.Seq;
         Screen.Sampler := Task_Stats.Get (Task_Stats.Sampler).Load;
         Screen.Filter := Task_Stats.Get (Task_Stats.Filter).Load;
         Pipeline_Scene.Push (Screen, F.Centi_C);
         Pipeline_Display.Show (Screen);
      end;
   end if;
end Filter_Job;
