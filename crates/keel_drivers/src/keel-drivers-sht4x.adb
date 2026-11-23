--  SPDX-License-Identifier: Apache-2.0
package body Keel.Drivers.SHT4x
  with SPARK_Mode
is
   use type Interfaces.Unsigned_32;

   function Eight_Steps (C : Byte) return Byte is
      R : Byte := C;
   begin
      for I in 1 .. 8 loop
         pragma Loop_Invariant (Bits (R, 9 - I) = Bits (C, 8));
         R := Step (R);
      end loop;
      return R;
   end Eight_Steps;

   --  A bus failure as the driver reports it
   function To_Reading (S : Keel.Bus.I2C.Status) return Reading_Status
   is (case S is
          when Ok        => Ok,
          when No_Device => No_Device,
          when others    => Bus_Error);

   procedure Start
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      Stat : out Reading_Status;
      Addr : Device_Address := Default_Address)
   is
   begin
      Bus.Write (Port, Addr, [0 => Measure_High], Dev.Last);
      Stat := To_Reading (Dev.Last);
      Dev.Busy := Stat = Ok;
   end Start;

   procedure Collect
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      T    : out Centi_Celsius;
      RH   : out Centi_Percent;
      Stat : out Reading_Status;
      Addr : Device_Address := Default_Address)
   is
      B : Byte_Array (0 .. 5);
   begin
      T := 0;
      RH := 0;
      if not Dev.Busy then
         Stat := Not_Ready;
         return;
      end if;
      Bus.Read (Port, Addr, B, Dev.Last);
      Dev.Busy := Dev.Last = No_Device;
      if Dev.Last = No_Device then
         --  It answered Start, so it is there: still measuring
         Stat := Not_Ready;
      elsif Dev.Last /= Ok then
         Stat := Bus_Error;
      elsif CRC8 (B (0), B (1)) /= B (2)
        or else CRC8 (B (3), B (4)) /= B (5)
      then
         Stat := Bad_CRC;
      else
         T := Temperature (Natural (B (0)) * 256 + Natural (B (1)));
         RH := Humidity (Natural (B (3)) * 256 + Natural (B (4)));
         Stat := Ok;
      end if;
   end Collect;

   procedure Serial_Number
     (Dev    : in out Device;
      Port   : in out Bus.Controller;
      Serial : out Interfaces.Unsigned_32;
      Stat   : out Reading_Status;
      Addr   : Device_Address := Default_Address)
   is
      B : Byte_Array (0 .. 5) := [others => 0];
   begin
      Serial := 0;
      if Dev.Busy then
         Stat := Not_Ready;
         return;
      end if;
      Bus.Write (Port, Addr, [0 => Read_Serial], Dev.Last);
      if Dev.Last = Ok then
         Bus.Read (Port, Addr, B, Dev.Last);
      end if;
      if Dev.Last /= Ok then
         Stat := To_Reading (Dev.Last);
      elsif CRC8 (B (0), B (1)) /= B (2)
        or else CRC8 (B (3), B (4)) /= B (5)
      then
         Stat := Bad_CRC;
      else
         Serial := Interfaces.Unsigned_32 (B (0)) * 2**24
           + Interfaces.Unsigned_32 (B (1)) * 2**16
           + Interfaces.Unsigned_32 (B (3)) * 2**8
           + Interfaces.Unsigned_32 (B (4));
         Stat := Ok;
      end if;
   end Serial_Number;
end Keel.Drivers.SHT4x;
