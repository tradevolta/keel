--  SPDX-License-Identifier: Apache-2.0
with Keel.Bus.I2C.Registers;

package body Keel.Drivers.BME280.I2C
  with SPARK_Mode
is
   package Regs is new Keel.Bus.I2C.Registers (Bus);

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      Stat : out Reading_Status;
      Addr : Device_Address := Default_Address)
   is
      Id : Byte;
      B1 : Block_1;
      B2 : Block_2 := [others => 0];
   begin
      Dev.Valid := False;
      Dev.Addr := Addr;
      Regs.Read_8 (Port, Addr, Reg_Id, Id, Dev.Last);
      if Dev.Last /= Ok then
         Stat := (if Dev.Last = No_Device then No_Device else Bus_Error);
         return;
      elsif Id /= Chip_Id then
         Stat := Wrong_Chip;
         return;
      end if;
      Regs.Read (Port, Addr, Reg_Calib_1, B1, Dev.Last);
      if Dev.Last = Ok then
         Regs.Read (Port, Addr, Reg_Calib_2, B2, Dev.Last);
      end if;
      --  ctrl_hum takes effect at the next write of ctrl_meas (5.4.3)
      if Dev.Last = Ok then
         Regs.Write_8 (Port, Addr, Reg_Ctrl_Hum, Hum_x1, Dev.Last);
      end if;
      if Dev.Last /= Ok then
         Stat := Bus_Error;
         return;
      end if;
      Dev.Cal := Decode (B1, B2);
      Dev.Valid := True;
      Stat := Ok;
   end Initialize;

   -----------
   -- Start --
   -----------

   procedure Start
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      Stat : out Reading_Status)
   is
   begin
      Regs.Write_8 (Port, Dev.Addr, Reg_Ctrl, Forced_x1, Dev.Last);
      Stat := (case Dev.Last is
                  when Ok        => Ok,
                  when No_Device => No_Device,
                  when others    => Bus_Error);
   end Start;

   -------------
   -- Collect --
   -------------

   procedure Collect
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      R    : out Reading;
      Stat : out Reading_Status)
   is
      S    : Byte;
      D    : Byte_Array (0 .. 7) := [others => 0];
      Fine : Fine_Temp;
      P    : Q24_8_Pa;
      H    : Q22_10_RH;
      P_Ok : Boolean;
      H_Ok : Boolean;
   begin
      R := (others => <>);
      Regs.Read_8 (Port, Dev.Addr, Reg_Status, S, Dev.Last);
      if Dev.Last = Ok and then (S and 2#1000#) /= 0 then
         Stat := Not_Ready;
         return;
      end if;
      if Dev.Last = Ok then
         Regs.Read (Port, Dev.Addr, Reg_Data, D, Dev.Last);
      end if;
      if Dev.Last /= Ok then
         Stat := (if Dev.Last = No_Device then No_Device else Bus_Error);
         return;
      end if;
      --  press_msb, _lsb, _xlsb [7:4], then temp, then hum (5.4.7-9)
      Compensate_T
        (Dev.Cal,
         Natural (D (3)) * 2**12 + Natural (D (4)) * 2**4
           + Natural (D (5)) / 16,
         R.Centi_C, Fine);
      Compensate_P
        (Dev.Cal, Fine,
         Natural (D (0)) * 2**12 + Natural (D (1)) * 2**4
           + Natural (D (2)) / 16,
         P, P_Ok);
      Compensate_H
        (Dev.Cal, Fine, Natural (D (6)) * 256 + Natural (D (7)),
         H, H_Ok);
      if not (P_Ok and H_Ok) then
         R := (others => <>);
         Stat := Out_Of_Range;
         return;
      end if;
      R.Pascals := Natural ((P + 128) / 256);
      R.Centi_RH := (H * 100 + 512) / 1_024;
      Stat := Ok;
   end Collect;
end Keel.Drivers.BME280.I2C;
