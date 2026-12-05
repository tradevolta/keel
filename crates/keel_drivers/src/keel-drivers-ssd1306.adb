--  SPDX-License-Identifier: Apache-2.0
with Interfaces;

package body Keel.Drivers.SSD1306
  with SPARK_Mode
is
   use type Interfaces.Unsigned_8;

   Commands : constant Byte := 16#00#;   --  Co = 0, D/C# = 0
   Data     : constant Byte := 16#40#;   --  Co = 0, D/C# = 1

   function To_Reading (S : Keel.Bus.I2C.Status) return Reading_Status
   is (case S is
          when Ok        => Ok,
          when No_Device => No_Device,
          when others    => Bus_Error);

   procedure Initialize
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      Stat : out Reading_Status;
      Addr : Device_Address := Address_SA0_Low) is
   begin
      Dev.Addr := Addr;
      Bus.Write (Port, Addr, Commands & Init_Sequence, Dev.Last);
      Stat := To_Reading (Dev.Last);
   end Initialize;

   procedure Clear (F : out Frame) is
   begin
      F := [others => [others => 0]];
   end Clear;

   function Bit (Y : Row) return Byte is
     (Interfaces.Shift_Left (Byte'(1), Y mod 8));

   procedure Set
     (F : in out Frame; X : Column; Y : Row; On : Boolean := True) is
   begin
      if On then
         F (Y / 8, X) := F (Y / 8, X) or Bit (Y);
      else
         F (Y / 8, X) := F (Y / 8, X) and not Bit (Y);
      end if;
   end Set;

   function Is_Set (F : Frame; X : Column; Y : Row) return Boolean is
     ((F (Y / 8, X) and Bit (Y)) /= 0);

   procedure Flush
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      F    : Frame;
      Stat : out Reading_Status)
   is
      Chunk : Byte_Array (0 .. Width) := [others => 0];
   begin
      --  Columns 0 to 127, pages 0 to 7 (10.1.4, 10.1.5)
      Bus.Write
        (Port, Dev.Addr,
         [Commands, 16#21#, 0, Width - 1, 16#22#, 0, Pages - 1],
         Dev.Last);
      for P in Page loop
         exit when Dev.Last /= Ok;
         Chunk (0) := Data;
         for X in Column loop
            Chunk (X + 1) := F (P, X);
         end loop;
         Bus.Write (Port, Dev.Addr, Chunk, Dev.Last);
      end loop;
      Stat := To_Reading (Dev.Last);
   end Flush;

   procedure Flush_Page
     (Dev  : in out Device;
      Port : in out Bus.Controller;
      F    : Frame;
      P    : Page;
      Stat : out Reading_Status)
   is
      Chunk : Byte_Array (0 .. Width) := [others => 0];
   begin
      Bus.Write
        (Port, Dev.Addr,
         [Commands, 16#21#, 0, Width - 1, 16#22#, Byte (P), Byte (P)],
         Dev.Last);
      if Dev.Last = Ok then
         Chunk (0) := Data;
         for X in Column loop
            Chunk (X + 1) := F (P, X);
         end loop;
         Bus.Write (Port, Dev.Addr, Chunk, Dev.Last);
      end if;
      Stat := To_Reading (Dev.Last);
   end Flush_Page;
end Keel.Drivers.SSD1306;
