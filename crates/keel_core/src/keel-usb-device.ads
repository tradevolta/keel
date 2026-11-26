--  SPDX-License-Identifier: Apache-2.0
--  Keel.USB.Device: the rules of USB 2.0, chapter 9, as functions.
--  Decide says what a device does with a standard request in each
--  state; Next cuts a data stage into packets. Both are proved;
--  Keel.USB.Device.Stack carries them out on a controller.
package Keel.USB.Device
  with Pure, SPARK_Mode
is
   --  The states of 9.1.1 that software sees: after a bus reset,
   --  after SET_ADDRESS, after SET_CONFIGURATION with a nonzero
   --  value. Suspend is kept apart, since a device keeps its state
   --  through it.
   type Device_State is (Default, Addressed, Configured);

   type Endpoint_Flags is array (Endpoint_Number, Direction) of Boolean;

   --  What the device knows when a request arrives
   type Knowledge is record
      State        : Device_State   := Default;
      --  The configuration in use, 0 for none
      Config       : Byte           := 0;
      --  bConfigurationValue of the one configuration it has
      Config_Value : Byte           := 1;
      Interfaces   : Byte           := 0;
      Self_Powered : Boolean        := False;
      Opened       : Endpoint_Flags := [others => [others => False]];
      Halted       : Endpoint_Flags := [others => [others => False]];
   end record;

   --  What to do. Stall: a request error (9.2.7). No_Data: accept,
   --  with only the status stage. Send_*: a data stage to the host.
   --  To_Class: not a request the stack answers; the class whose
   --  interface wIndex names gets it.
   type Action is
     (Stall, No_Data, Send_Device, Send_Configuration, Send_String,
      Send_Status, Send_Byte, To_Class);

   --  And what changes once the status stage is done
   type Effect is
     (Nothing, New_Address, New_Configuration, Halt, Unhalt);

   type Decision is record
      Act     : Action         := Stall;
      Change  : Effect         := Nothing;
      Address : Device_Address := 0;
      Config  : Byte           := 0;
      Target  : Endpoint       := (0, Data_Out);
      --  Send_String's index, or Send_Byte's byte
      Value   : Byte           := 0;
      --  Send_Status's two bytes
      Status  : Word           := 0;
   end record;

   --  GET_DESCRIPTOR for the device qualifier, which a device that
   --  runs only at full speed must refuse (9.6.2)
   function Asks_Qualifier (S : Setup_Packet) return Boolean is
     (S.Kind = Standard and then S.Request = Get_Descriptor
      and then S.Target = To_Device
      and then High (S.Value) = Qualifier_Type);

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

   --  One packet of a data stage of Total bytes, Sent of them gone:
   --  at most Max_Packet bytes. The stage ends with a short packet,
   --  which may be empty, or when the host has all it asked for
   --  (5.5.3, 8.5.3): Last says this packet is the final one.
   type Chunk is record
      Length : Packet_Length := 0;
      Last   : Boolean       := True;
   end record;

   function Next (Total, Sent : Natural; Asked : Word) return Chunk
     with Pre  => Total <= Natural (Asked) and then Sent <= Total,
          Post => Next'Result.Length
                    = Natural'Min (Max_Packet, Total - Sent)
                  and then Next'Result.Last
                    = (Next'Result.Length < Max_Packet
                       or else Sent + Next'Result.Length
                               = Natural (Asked));

   --  What a class does with a request the stack passes it.
   --  Status_Only: accept it, no data stage. Expect_Data: take the
   --  host's wLength bytes, then accept. Send_Data: answer with the
   --  bytes it gives. Refuse: stall.
   type Class_Action is (Refuse, Status_Only, Expect_Data, Send_Data);

   --  A class's answer is at most 256 bytes
   subtype Reply_Bytes is Byte_Array (0 .. 255);

   --  How much of Available a data stage sends: no more than asked
   function Answer_Length (Available : Natural; Asked : Word)
     return Natural is (Natural'Min (Available, Natural (Asked)));
end Keel.USB.Device;
