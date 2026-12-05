package Motor_IO is
   --  The PWM's level for 100 %
   function Full return Keel.Drivers.TB6612.Full_Scale;

   --  The encoder, the bridge (in standby) and the probe
   procedure Initialize (Stat : out Keel.Status);

   --  From the task that calls the rest: its core's cycle counter
   procedure Start_Cycle_Counter;
   function Cycles return Interfaces.Unsigned_32;

   procedure Read_Count
     (Value : out Keel.Encoder.Count; Stat : out Keel.Status);

   procedure Arm
     (Want : Keel.Drivers.TB6612.Command; Done : out Boolean);
   procedure Disarm;
   procedure Drive (Want : Keel.Drivers.TB6612.Command);
   function Is_Armed return Boolean;
   function Applied return Keel.Drivers.TB6612.Command;

   --  High while the control job runs
   procedure Probe (High : Boolean);

   --  The pins and the hardware, for the banner
   function Name return String;
end Motor_IO;
