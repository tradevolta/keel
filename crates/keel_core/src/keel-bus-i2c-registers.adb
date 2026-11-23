--  SPDX-License-Identifier: Apache-2.0
package body Keel.Bus.I2C.Registers
  with SPARK_Mode
is
   use type Interfaces.Unsigned_16;

   procedure Read
     (Port : in out Bus.Controller;
      Dev  : Device_Address;
      Reg  : Byte;
      Data : out Byte_Array;
      Stat : out Status) is
   begin
      Bus.Write_Read (Port, Dev, [0 => Reg], Data, Stat);
   end Read;

   procedure Read_8
     (Port  : in out Bus.Controller;
      Dev   : Device_Address;
      Reg   : Byte;
      Value : out Byte;
      Stat  : out Status)
   is
      B : Byte_Array (0 .. 0);
   begin
      Read (Port, Dev, Reg, B, Stat);
      Value := B (0);
   end Read_8;

   function Join (B : Byte_Array; Order : Byte_Order) return Word is
     (if Order = MSB_First
      then Word (B (B'First)) * 256 + Word (B (B'First + 1))
      else Word (B (B'First + 1)) * 256 + Word (B (B'First)))
     with Pre => B'Length = 2;

   procedure Read_16
     (Port  : in out Bus.Controller;
      Dev   : Device_Address;
      Reg   : Byte;
      Value : out Word;
      Stat  : out Status;
      Order : Byte_Order := MSB_First)
   is
      B : Byte_Array (0 .. 1);
   begin
      Read (Port, Dev, Reg, B, Stat);
      Value := Join (B, Order);
   end Read_16;

   procedure Write
     (Port : in out Bus.Controller;
      Dev  : Device_Address;
      Reg  : Byte;
      Data : Byte_Array;
      Stat : out Status)
   is
      Frame : Byte_Array (0 .. Data'Length) := [others => 0];
   begin
      Frame (0) := Reg;
      for I in Data'Range loop
         Frame (I - Data'First + 1) := Data (I);
      end loop;
      Bus.Write (Port, Dev, Frame, Stat);
   end Write;

   procedure Write_8
     (Port  : in out Bus.Controller;
      Dev   : Device_Address;
      Reg   : Byte;
      Value : Byte;
      Stat  : out Status) is
   begin
      Bus.Write (Port, Dev, [Reg, Value], Stat);
   end Write_8;

   procedure Write_16
     (Port  : in out Bus.Controller;
      Dev   : Device_Address;
      Reg   : Byte;
      Value : Word;
      Stat  : out Status;
      Order : Byte_Order := MSB_First)
   is
      Hi : constant Byte := Byte (Value / 256);
      Lo : constant Byte := Byte (Value mod 256);
   begin
      if Order = MSB_First then
         Bus.Write (Port, Dev, [Reg, Hi, Lo], Stat);
      else
         Bus.Write (Port, Dev, [Reg, Lo, Hi], Stat);
      end if;
   end Write_16;

   procedure Probe
     (Port    : in out Bus.Controller;
      Dev     : Device_Address;
      Present : out Boolean;
      Stat    : out Status)
   is
      B : Byte_Array (0 .. 0);
   begin
      Bus.Read (Port, Dev, B, Stat);
      Present := Stat = Ok;
   end Probe;

   procedure Scan
     (Port  : in out Bus.Controller;
      Found : out Presence;
      Count : out Natural;
      Stat  : out Status)
   is
      Here : Boolean;
   begin
      Found := [others => False];
      Count := 0;
      for Dev in Device_Address loop
         pragma Loop_Invariant
           (Count <= Natural (Dev) - Natural (Device_Address'First));
         Probe (Port, Dev, Here, Stat);
         if Here then
            Found (Dev) := True;
            Count := Count + 1;
         elsif Stat /= No_Device then
            return;
         end if;
      end loop;
      Stat := Ok;
   end Scan;

   procedure Read_Word
     (Port     : in out Bus.Controller;
      Address  : Natural;
      Register : Natural;
      Value    : out Natural;
      Stat     : out Keel.Status)
   is
      W : Word;
      S : Status;
   begin
      Value := 0;
      if Address not in 16#08# .. 16#77#
        or else Register > 255
      then
         Stat := Not_Supported;
         return;
      end if;
      Read_16 (Port, Device_Address (Address), Byte (Register), W, S);
      if S = Ok then
         Value := Natural (W);
         Stat := Keel.Ok;
      else
         Stat := Timeout;
      end if;
   end Read_Word;

   procedure Write_Word
     (Port     : in out Bus.Controller;
      Address  : Natural;
      Register : Natural;
      Value    : Natural;
      Stat     : out Keel.Status)
   is
      S : Status;
   begin
      if Address not in 16#08# .. 16#77#
        or else Register > 255 or else Value > 16#FFFF#
      then
         Stat := Not_Supported;
         return;
      end if;
      Write_16 (Port, Device_Address (Address), Byte (Register),
                Word (Value), S);
      Stat := (if S = Ok then Keel.Ok else Timeout);
   end Write_Word;
end Keel.Bus.I2C.Registers;
