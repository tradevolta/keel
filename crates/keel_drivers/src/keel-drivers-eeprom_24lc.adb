--  SPDX-License-Identifier: Apache-2.0
package body Keel.Drivers.EEPROM_24LC
  with SPARK_Mode
is
   use type Keel.Time.Time;

   --  The two address bytes, most significant first
   function High (Offset : Natural) return Byte is
     (Byte (Offset / 256 mod 256));
   function Low (Offset : Natural) return Byte is
     (Byte (Offset mod 256));

   procedure Read
     (Port : in out Bus.Controller;
      Offset : Natural;
      Data : out Byte_Array;
      Stat : out Status;
      Addr : Device_Address := Default_Address)
   is
      Piece : constant := 128;
      Done : Natural := 0;
      N : Positive;
   begin
      Data := [others => 0];
      Stat := Ok;
      while Done < Data'Length loop
         pragma Loop_Invariant (Done < Data'Length);
         pragma Loop_Variant (Increases => Done);
         N := Natural'Min (Piece, Data'Length - Done);
         Bus.Write_Read
           (Port, Addr, [High (Offset + Done), Low (Offset + Done)],
            Data (Data'First + Done .. Data'First + (Done + N - 1)),
            Stat);
         exit when Stat /= Ok;
         Done := Done + N;
      end loop;
   end Read;

   procedure Write
     (Port : in out Bus.Controller;
      Offset : Natural;
      Data : Byte_Array;
      Stat : out Status;
      Addr : Device_Address := Default_Address)
   is
      Frame : Byte_Array (0 .. 129) := [others => 0];
      Done : Natural := 0;
      N : Positive;
      Deadline : Keel.Time.Time;
   begin
      Stat := Ok;
      while Done < Data'Length loop
         pragma Loop_Invariant (Done < Data'Length);
         pragma Loop_Variant (Increases => Done);
         N := Chunk (Offset + Done, Data'Length - Done);
         Frame (0) := High (Offset + Done);
         Frame (1) := Low (Offset + Done);
         Frame (2 .. N + 1) :=
           Data (Data'First + Done .. Data'First + (Done + N - 1));
         Bus.Write (Port, Addr, Frame (0 .. N + 1), Stat);
         exit when Stat /= Ok;
         --  ACK polling: the chip refuses its address while it
         --  programs. Sending the next address is harmless.
         Deadline := Timer.Clock + Keel.Time.Microseconds (Poll_Limit);
         loop
            Bus.Write (Port, Addr, Frame (0 .. 1), Stat);
            exit when Stat /= No_Device or else Timer.Clock >= Deadline;
         end loop;
         if Stat = No_Device then
            Stat := Timeout;
         end if;
         exit when Stat /= Ok;
         Done := Done + N;
      end loop;
   end Write;
end Keel.Drivers.EEPROM_24LC;
