--  SPDX-License-Identifier: Apache-2.0
package body Keel.USB.Device
  with SPARK_Mode
is
   --  A request error (9.2.7): the default Decision, a stall
   Request_Error : constant Decision := (others => <>);

   function Act (A : Action) return Decision is
     ((Request_Error with delta Act => A));

   --  GET_DESCRIPTOR: the type is wValue's high byte, the index its
   --  low byte (9.4.3). A class descriptor, such as HID's report
   --  descriptor, is asked of an interface.
   function Descriptor (S : Setup_Packet) return Decision is
     (if not S.To_Host or else S.Length = 0 then Request_Error
      elsif S.Target = To_Interface then Act (To_Class)
      elsif S.Target /= To_Device then Request_Error
      elsif High (S.Value) = Device_Type then Act (Send_Device)
      elsif High (S.Value) = Configuration_Type
        and then Low (S.Value) = 0
      then Act (Send_Configuration)
      elsif High (S.Value) = String_Type then
        (Act (Send_String) with delta Value => Low (S.Value))
      else Request_Error)
     with Pre => S.Kind = Standard and then S.Request = Get_Descriptor;

   --  SET_ADDRESS (9.4.6): an address up to 127, no data stage
   function Address (S : Setup_Packet; K : Knowledge) return Decision
   is (if S.To_Host or else S.Target /= To_Device
         or else S.Value > 127 or else S.Index /= 0
         or else S.Length /= 0 or else K.State = Configured
       then Request_Error
       else (Act (No_Data) with delta
               Change  => New_Address,
               Address => Device_Address (S.Value)));

   --  SET_CONFIGURATION (9.4.7): 0, or the device's one value
   function Configure (S : Setup_Packet; K : Knowledge) return Decision
   is (if S.To_Host or else S.Target /= To_Device
         or else S.Length /= 0 or else K.State = Default
         or else S.Value > 255
         or else Byte (S.Value) not in 0 | K.Config_Value
       then Request_Error
       else (Act (No_Data) with delta
               Change => New_Configuration,
               Config => Byte (S.Value)));

   function Target_Of (S : Setup_Packet) return Endpoint is
     (From_Address_Byte (Low (S.Index)));

   --  An endpoint other than 0 that the configuration opened
   function Is_Open (E : Endpoint; K : Knowledge) return Boolean is
     (E.Number /= 0 and then K.State = Configured
      and then K.Opened (E.Number, E.Dir));

   function Is_Interface (S : Setup_Packet; K : Knowledge)
     return Boolean is
     (K.State = Configured and then S.Index < Word (K.Interfaces));

   --  GET_STATUS (9.4.5): two bytes. A device's bit 0 is
   --  self-powered; an endpoint's bit 0 is halted.
   function Status (S : Setup_Packet; K : Knowledge) return Decision
   is (if not S.To_Host or else S.Length /= 2 or else S.Value /= 0
       then Request_Error
       else
         (case S.Target is
             when To_Device =>
               (Act (Send_Status) with delta
                  Status => (if K.Self_Powered then 1 else 0)),
             when To_Interface =>
               (if Is_Interface (S, K) then Act (Send_Status)
                else Request_Error),
             when To_Endpoint =>
               (if Target_Of (S).Number = 0 then Act (Send_Status)
                elsif Is_Open (Target_Of (S), K) then
                  (Act (Send_Status) with delta
                     Status =>
                       (if K.Halted (Target_Of (S).Number,
                                     Target_Of (S).Dir)
                        then 1 else 0))
                else Request_Error),
             when To_Other => Request_Error));

   --  CLEAR_FEATURE and SET_FEATURE (9.4.1, 9.4.9). Keel offers no
   --  remote wakeup and no test modes, so only ENDPOINT_HALT; on
   --  endpoint 0 it is accepted and changes nothing.
   function Feature (S : Setup_Packet; K : Knowledge) return Decision
   is (if S.To_Host or else S.Length /= 0
         or else S.Target /= To_Endpoint
         or else S.Value /= Endpoint_Halt
       then Request_Error
       elsif Target_Of (S).Number = 0 then Act (No_Data)
       elsif Is_Open (Target_Of (S), K) then
         (Act (No_Data) with delta
            Change => (if S.Request = Set_Feature then Halt
                       else Unhalt),
            Target => Target_Of (S))
       else Request_Error)
     with Pre => S.Request in Clear_Feature | Set_Feature;

   function Decide (S : Setup_Packet; K : Knowledge) return Decision is
   begin
      if S.Kind /= Standard then
         return Act (To_Class);
      elsif S.Request = Get_Descriptor then
         return Descriptor (S);
      elsif S.Request = Set_Address then
         return Address (S, K);
      elsif K.State = Default then
         --  Before an address, nothing else is defined (9.4)
         return Request_Error;
      end if;
      case S.Request is
         when Set_Configuration =>
            return Configure (S, K);
         when Get_Configuration =>
            return
              (if S.To_Host and then S.Length = 1
                 and then S.Target = To_Device
               then (Act (Send_Byte) with delta Value => K.Config)
               else Request_Error);
         when Get_Status =>
            return Status (S, K);
         when Clear_Feature | Set_Feature =>
            return Feature (S, K);
         when Get_Interface =>
            return
              (if S.To_Host and then S.Length = 1
                 and then S.Target = To_Interface
                 and then Is_Interface (S, K)
               then Act (Send_Byte)
               else Request_Error);
         when Set_Interface =>
            --  Every Keel interface has only alternate setting 0
            return
              (if not S.To_Host and then S.Length = 0
                 and then S.Target = To_Interface
                 and then Is_Interface (S, K) and then S.Value = 0
               then Act (No_Data)
               else Request_Error);
         when others =>
            return Request_Error;
      end case;
   end Decide;

   function Next (Total, Sent : Natural; Asked : Word) return Chunk is
      Len : constant Packet_Length :=
        Natural'Min (Max_Packet, Total - Sent);
   begin
      return (Length => Len,
              Last   => Len < Max_Packet
                        or else Sent + Len = Natural (Asked));
   end Next;
end Keel.USB.Device;
