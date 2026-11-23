--  SPDX-License-Identifier: Apache-2.0
with Interfaces;
with Keel.Bus.I2C.Registers;

package body Keel.Drivers.VEML7700.I2C
  with SPARK_Mode
is
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_16;

   package Regs is new Keel.Bus.I2C.Registers (Bus);
   use Regs;

   function To_Reading (S : Keel.Bus.I2C.Status) return Reading_Status
   is (case S is
          when Ok        => Ok,
          when No_Device => No_Device,
          when others    => Bus_Error);

   --  Change the setting as the flow chart does: shut down, then
   --  power on at the new setting
   procedure Apply
     (Dev : in out Device; Port : in out Bus.Controller) is
   begin
      Write_16 (Port, Dev.Addr, Reg_Conf,
                Word (Config (Dev.Now, Shut_Down => True)), Dev.Last,
                LSB_First);
      if Dev.Last = Ok then
         Write_16 (Port, Dev.Addr, Reg_Conf,
                   Word (Config (Dev.Now, Shut_Down => False)),
                   Dev.Last, LSB_First);
      end if;
   end Apply;

   procedure Initialize
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      Stat : out Reading_Status;
      Addr : Device_Address := Default_Address)
   is
      Id : Word;
   begin
      Dev.Addr := Addr;
      Dev.Now := First;
      Dev.Steps := 0;
      Read_16 (Port, Addr, Reg_Id, Id, Dev.Last, LSB_First);
      if Dev.Last /= Ok then
         Stat := To_Reading (Dev.Last);
      elsif Byte (Id mod 256) /= Device_Id then
         Stat := Wrong_Chip;
      else
         Apply (Dev, Port);
         Stat := To_Reading (Dev.Last);
      end if;
   end Initialize;

   procedure Step
     (Dev    : in out Device;
      Port   : in out Bus.Controller;
      Lux    : out Milli_Lux;
      Counts : out Count;
      Done   : out Boolean;
      Stat   : out Reading_Status)
   is
      Raw   : Word;
      Taken : constant Setting := Dev.Now;
      D     : Decision;
      Valid : Boolean;
   begin
      Lux := 0;
      Counts := 0;
      Done := True;
      Read_16 (Port, Dev.Addr, Reg_ALS, Raw, Dev.Last, LSB_First);
      if Dev.Last /= Ok then
         Stat := To_Reading (Dev.Last);
         return;
      end if;
      Counts := Natural (Raw);
      Next (Dev.Now, Counts, D);
      if D = Measure_Again and then Dev.Steps < Max_Steps then
         Dev.Steps := Dev.Steps + 1;
         Apply (Dev, Port);
         Done := False;
         Stat := To_Reading (Dev.Last);
         if Stat /= Ok then
            Done := True;
         end if;
         return;
      end if;
      --  Use_It, or the step limit: the light from the count at the
      --  setting it was taken at
      To_Lux (Taken, Counts, Lux, Valid);
      Stat := (if Valid then Ok else Out_Of_Range);
      Dev.Now := First;
      Dev.Steps := 0;
      Apply (Dev, Port);
      if Stat = Ok and then Dev.Last /= Ok then
         Lux := 0;
         Stat := To_Reading (Dev.Last);
      end if;
   end Step;
end Keel.Drivers.VEML7700.I2C;
