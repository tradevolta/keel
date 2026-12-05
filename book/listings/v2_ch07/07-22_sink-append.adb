procedure Append (Name, Header, Line : String; Good : out Boolean)
is
   R : Result;
begin
   Good := False;
   if not Ready or else Name'Length > Open_Name'Length then
      Fails := Fails + 1;
      return;
   end if;
   if Open_Length = 0 or else Open_Name (1 .. Open_Length) /= Name
   then
      if FAT.Is_Open (Log_File) then
         FAT.Close (Volume, Card, Log_File, R);
      end if;
      Open_Length := 0;
      FAT.Open (Volume, Card, Log_File, Name, FAT.Append, R);
      if R /= Ok then
         Last_Result := R;
         Fails := Fails + 1;
         return;
      end if;
      Open_Name (1 .. Name'Length) := Name;
      Open_Length := Name'Length;
      if FAT.Size (Log_File) = 0 then
         FAT.Write (Volume, Card, Log_File, Bytes (Header & LF), R);
      end if;
   end if;
   FAT.Write (Volume, Card, Log_File, Bytes (Line & LF), R);
   if R = Ok then
      FAT.Sync (Volume, Card, Log_File, R);
   end if;
   Last_Result := R;
   if R = Ok then
      Good := True;
   else
      Drop;
   end if;
end Append;
