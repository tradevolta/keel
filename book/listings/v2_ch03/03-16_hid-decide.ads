--  The requests the keyboard answers: GET_DESCRIPTOR for its HID
--  and report descriptors, and the class requests of 7.2
function Decide (S : Setup_Packet) return Class_Action is
  (if S.Target /= To_Interface then Refuse
   elsif S.Kind = Standard then
     (if S.Request = Get_Descriptor and then S.To_Host
        and then S.Length > 0
        and then High (S.Value) in HID_Type | Report_Type
      then Send_Data
      else Refuse)
   elsif S.Kind /= Class then Refuse
   elsif S.Request in Get_Report | Get_Idle | Get_Protocol then
     (if S.To_Host and then S.Length > 0 then Send_Data
      else Refuse)
   elsif S.Request = Set_Report then
     (if not S.To_Host and then S.Length in 1 .. 8 then Expect_Data
      else Refuse)
   elsif S.Request = Set_Idle then
     (if not S.To_Host and then S.Length = 0 then Status_Only
      else Refuse)
   elsif S.Request = Set_Protocol then
     (if not S.To_Host and then S.Length = 0 and then S.Value <= 1
      then Status_Only
      else Refuse)
   else Refuse);
