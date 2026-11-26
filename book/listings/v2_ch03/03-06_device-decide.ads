--  The rules GNATprove checks. An address only before a
--  configuration, and the one asked for; a configuration only
--  once addressed, and only 0 or the device's own; a halt only
--  on an open endpoint other than 0, once configured; nothing
--  sent that the host didn't ask for, and no status-only answer
--  to a request with a data stage.
function Decide (S : Setup_Packet; K : Knowledge) return Decision
  with Post =>
    (if S.Kind /= Standard then Decide'Result.Act = To_Class)
    and then
    (if Decide'Result.Change = New_Address then
       K.State /= Configured
       and then Decide'Result.Act = No_Data
       and then Word (Decide'Result.Address) = S.Value)
    and then
    (if Decide'Result.Change = New_Configuration then
       K.State /= Default
       and then Decide'Result.Act = No_Data
       and then Decide'Result.Config in 0 | K.Config_Value)
    and then
    (if Decide'Result.Change in Halt | Unhalt then
       K.State = Configured
       and then Decide'Result.Target.Number /= 0
       and then K.Opened (Decide'Result.Target.Number,
                          Decide'Result.Target.Dir))
    and then (if Asks_Qualifier (S) then Decide'Result.Act = Stall)
    and then
    (if Decide'Result.Act in Send_Device .. Send_Byte then
       S.To_Host and then S.Length > 0)
    and then
    (if Decide'Result.Act = No_Data then
       not S.To_Host and then S.Length = 0);
