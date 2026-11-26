procedure Press
  (Mods : Modifiers; Key : Usage; Queued : out Boolean) is
begin
   Queued := Capacity - Length (Queue) >= 2;
   if Queued then
      Push (Queue, (Mods => Mods, Keys => [Key, 0, 0, 0, 0, 0]));
      Push (Queue, Released);
   end if;
end Press;

procedure Type_Text (Text : String; Count : out Natural) is
   Key    : Usage;
   Shift  : Boolean;
   Found  : Boolean;
   Queued : Boolean;
begin
   Count := 0;
   for Ch of Text loop
      Key_For (Ch, Key, Shift, Found);
      if Found then
         Press
           ([Left_Shift => Shift, others => False], Key, Queued);
         exit when not Queued;
      end if;
      Count := Count + 1;
   end loop;
end Type_Text;
