--  The requests the port answers; anything else is refused
function Decide (S : Setup_Packet) return Class_Action is
  (if S.Kind /= Class or else S.Target /= To_Interface then Refuse
   elsif S.Request = Set_Line_Coding then
     (if not S.To_Host and then S.Length = 7 then Expect_Data
      else Refuse)
   elsif S.Request = Get_Line_Coding then
     (if S.To_Host and then S.Length > 0 then Send_Data
      else Refuse)
   elsif S.Request in Set_Control_Line_State | Send_Break then
     (if not S.To_Host and then S.Length = 0 then Status_Only
      else Refuse)
   else Refuse);
