--  SPDX-License-Identifier: Apache-2.0
package body Keel.Bus.I2C.Fake is
   type Memory is array (Byte) of Byte;
   type Target_Kind is (Absent, Registers, Model);
   type Target is record
      Kind     : Target_Kind := Absent;
      Mem      : Memory := [others => 0];
      Pointer  : Byte := 0;
      On_Write : Writer;
      On_Read  : Reader;
   end record;

   Targets  : array (Device_Address) of Target;
   Held     : Natural := 0;       --  clocks until SDA is let go
   SCL_Low  : Boolean := False;   --  what the controller drives
   SDA_Low  : Boolean := False;
   Log      : array (1 .. Log_Size) of Entry_Record;
   Logged   : Natural := 0;
   Stats    : Counts;

   procedure Open (Bus : in out Controller; Rate : Bus_Rate := 100_000)
   is
   begin
      Bus.Rate := Rate;
   end Open;

   procedure Note
     (Bus : Controller; What : Kind; Addr : Device_Address;
      Out_N, In_N : Natural; Stat : Status)
   is
      Bytes : constant Natural := 1 + Out_N + In_N
        + (if What = WR then 1 else 0);
   begin
      if Logged < Log_Size then
         Logged := Logged + 1;
         Log (Logged) := (What, Addr, Out_N, In_N, Stat);
      end if;
      Stats.Transfers := Stats.Transfers + 1;
      Stats.Bytes := Stats.Bytes + Bytes;
      Stats.Busy_ns := Stats.Busy_ns
        + Long_Long_Integer (Bytes) * 9 * 1_000_000_000
          / Long_Long_Integer (Bus.Rate);
   end Note;

   --  The address phase; a register file also takes the bytes
   procedure Send
     (To : Device_Address; Data : Byte_Array; Stat : out Status)
   is
      T   : Target renames Targets (To);
      Ack : Boolean;
   begin
      if Held > 0 then
         Stat := Bus_Stuck;
         return;
      end if;
      case T.Kind is
         when Absent =>
            Stat := No_Device;
         when Registers =>
            for I in Data'Range loop
               if I = Data'First then
                  T.Pointer := Data (I);
               else
                  T.Mem (T.Pointer) := Data (I);
                  T.Pointer := T.Pointer + 1;
               end if;
            end loop;
            Stat := Ok;
         when Model =>
            T.On_Write (To, Data, Ack);
            Stat := (if Ack then Ok else No_Device);
      end case;
   end Send;

   procedure Receive
     (From : Device_Address; Data : out Byte_Array; Stat : out Status)
   is
      T   : Target renames Targets (From);
      Ack : Boolean;
   begin
      Data := [others => 16#FF#];
      if Held > 0 then
         Stat := Bus_Stuck;
         return;
      end if;
      case T.Kind is
         when Absent =>
            Stat := No_Device;
         when Registers =>
            for I in Data'Range loop
               Data (I) := T.Mem (T.Pointer);
               T.Pointer := T.Pointer + 1;
            end loop;
            Stat := Ok;
         when Model =>
            T.On_Read (From, Data, Ack);
            Stat := (if Ack then Ok else No_Device);
      end case;
   end Receive;

   procedure Write
     (Bus  : in out Controller;
      To   : Device_Address;
      Data : Byte_Array;
      Stat : out Status) is
   begin
      Send (To, Data, Stat);
      Note (Bus, W, To, Data'Length, 0, Stat);
   end Write;

   procedure Read
     (Bus  : in out Controller;
      From : Device_Address;
      Data : out Byte_Array;
      Stat : out Status) is
   begin
      Receive (From, Data, Stat);
      Note (Bus, R, From, 0, Data'Length, Stat);
   end Read;

   procedure Write_Read
     (Bus     : in out Controller;
      To      : Device_Address;
      Command : Byte_Array;
      Data    : out Byte_Array;
      Stat    : out Status) is
   begin
      Send (To, Command, Stat);
      if Stat = Ok then
         Receive (To, Data, Stat);
      else
         Data := [others => 16#FF#];
      end if;
      Note (Bus, WR, To, Command'Length, Data'Length, Stat);
   end Write_Read;

   procedure Attach_Registers (Addr : Device_Address) is
   begin
      Targets (Addr) := (Kind => Registers, others => <>);
   end Attach_Registers;

   procedure Attach_Model
     (Addr : Device_Address; On_Write : Writer; On_Read : Reader) is
   begin
      Targets (Addr) :=
        (Kind => Model, On_Write => On_Write, On_Read => On_Read,
         others => <>);
   end Attach_Model;

   procedure Detach (Addr : Device_Address) is
   begin
      Targets (Addr) := (others => <>);
   end Detach;

   procedure Poke (Addr : Device_Address; Reg : Byte; Data : Byte_Array)
   is
      R : Byte := Reg;
   begin
      for B of Data loop
         Targets (Addr).Mem (R) := B;
         R := R + 1;
      end loop;
   end Poke;

   function Peek (Addr : Device_Address; Reg : Byte) return Byte is
     (Targets (Addr).Mem (Reg));

   procedure Hold_SDA (Clocks : Positive) is
   begin
      Held := Clocks;
   end Hold_SDA;

   function SDA_Held return Boolean is (Held > 0);

   procedure Pull_SCL (Low : Boolean) is
   begin
      --  The target shifts a bit out on each falling edge it sees
      --  after a rising one; one full clock lets go of one bit
      if SCL_Low and then not Low then
         Stats.Clocks := Stats.Clocks + 1;
         if Held > 0 then
            Held := Held - 1;
         end if;
      end if;
      SCL_Low := Low;
   end Pull_SCL;

   procedure Pull_SDA (Low : Boolean) is
   begin
      SDA_Low := Low;
   end Pull_SDA;

   function SCL_High return Boolean is (not SCL_Low);
   function SDA_High return Boolean is (not SDA_Low and then Held = 0);

   procedure Wait_Half is null;

   function Log_Length return Natural is (Logged);
   function Log_Entry (N : Positive) return Entry_Record is (Log (N));
   function Statistics return Counts is (Stats);

   procedure Reset_Bus is
   begin
      Targets := [others => (others => <>)];
      Held := 0;
      SCL_Low := False;
      SDA_Low := False;
      Logged := 0;
      Stats := (others => <>);
   end Reset_Bus;
end Keel.Bus.I2C.Fake;
