--  SPDX-License-Identifier: Apache-2.0
procedure Keel.Bus.I2C.Clear
  (Result : out Clear_Result; Clocks : out Natural)
  with SPARK_Mode
is
   --  A target may stretch SCL: wait up to this many half periods
   --  for it to let go before calling SCL stuck
   Stretch : constant := 100;

   --  Release SCL and wait for it to go high
   procedure Raise_SCL (Up : out Boolean) is
   begin
      Pull_SCL (False);
      Up := SCL_High;
      for Try in 1 .. Stretch loop
         exit when Up;
         Wait_Half;
         Up := SCL_High;
      end loop;
   end Raise_SCL;

   Up : Boolean;
begin
   Clocks := 0;
   Pull_SDA (False);
   Raise_SCL (Up);
   if not Up then
      Result := SCL_Stuck;
      return;
   end if;

   Result := Was_Idle;
   if not SDA_High then
      --  One clock at a time until the target lets SDA go
      Result := SDA_Stuck;
      for N in 1 .. 9 loop
         pragma Loop_Invariant
           (Clocks = N - 1 and then Result = SDA_Stuck);
         Pull_SCL (True);
         Wait_Half;
         Raise_SCL (Up);
         Clocks := N;
         if not Up then
            Result := SCL_Stuck;
            return;
         end if;
         Wait_Half;
         if SDA_High then
            Result := Recovered;
            exit;
         end if;
      end loop;
      if Result = SDA_Stuck then
         return;
      end if;
   end if;

   --  A STOP: SDA low while SCL is low, SCL high, then SDA high
   Pull_SCL (True);
   Wait_Half;
   Pull_SDA (True);
   Wait_Half;
   Raise_SCL (Up);
   Wait_Half;
   Pull_SDA (False);
   Wait_Half;
end Keel.Bus.I2C.Clear;
