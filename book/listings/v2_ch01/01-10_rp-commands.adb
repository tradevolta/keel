--  Commands: the writes, then a read for each byte wanted. A
--  RESTART turns the bus round; the last command carries the
--  STOP (12.2.7.1).
while S.Next < Total and then R.IC_STATUS.TFNF = NOT_FULL loop
   declare
      K    : constant Natural := S.Next;
      Last : constant IC_DATA_CMD_STOP_Field :=
        (if K = Total - 1 then ENABLE else DISABLE);
   begin
      if K < S.Out_N then
         R.IC_DATA_CMD :=
           (DAT => IC_DATA_CMD_DAT_Field (S.Out_Data (K)),
            CMD => WRITE, STOP => Last, others => <>);
      else
         R.IC_DATA_CMD :=
           (CMD     => READ,
            RESTART => (if K = S.Out_N and then S.Out_N > 0
                        then ENABLE else DISABLE),
            STOP    => Last, others => <>);
      end if;
      S.Next := K + 1;
   end;
end loop;
