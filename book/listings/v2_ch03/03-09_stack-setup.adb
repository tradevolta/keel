procedure Setup (C : in out Port.Controller; S : Setup_Packet) is
   Last  : Natural;
   Found : Boolean;
begin
   Request := S;
   Pending := Decide (S, K);
   Bump (Stats.Setups);
   case Pending.Act is
      when Stall =>
         Refuse (C);
      when No_Data =>
         Note (Stalled => False, Bytes => 0);
         Send_Status (C);
      when Send_Device =>
         Buffer (0 .. 17) := D.Encode (Device);
         Send_Data (C, 18);
      when Send_Configuration =>
         D.Encode (Config, Buffer, Last);
         Send_Data (C, Last + 1);
      when Send_String =>
         D.Encode_String
           (Strings, Pending.Value, Buffer, Last, Found);
         if Found then
            Send_Data (C, Last + 1);
         else
            Refuse (C);
         end if;
      when Send_Status =>
         Buffer (0 .. 1) :=
           [Low (Pending.Status), High (Pending.Status)];
         Send_Data (C, 2);
      when Send_Byte =>
         Buffer (0) := Pending.Value;
         Send_Data (C, 1);
      when To_Class =>
         To_The_Class (C);
   end case;
end Setup;
