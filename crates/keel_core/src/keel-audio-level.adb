--  SPDX-License-Identifier: Apache-2.0
with Keel.Audio.Tables; use Keel.Audio.Tables;

package body Keel.Audio.Level
  with SPARK_Mode
is
   procedure Reset (M : out Meter; Window : Window_Length) is
   begin
      M := (Window => Window, Count => 0, Sum => 0);
   end Reset;

   procedure Add
     (M : in out Meter; X : Sample; Done : out Boolean; Mean : out Power)
   is
      Square : constant Long_Long_Integer :=
        Long_Long_Integer (X) * Long_Long_Integer (X);
      Sum    : constant Long_Long_Integer := M.Sum + Square;
   begin
      if M.Count + 1 = M.Window then
         Mean := Sum / Long_Long_Integer (M.Window);
         Done := True;
         M := (Window => M.Window, Count => 0, Sum => 0);
      else
         Mean := 0;
         Done := False;
         M := (Window => M.Window, Count => M.Count + 1, Sum => Sum);
      end if;
   end Add;

   --  10 log10 P = 10 log10 2 * (E + log2 (P / 2**E)), where 2**E is
   --  the highest power of two in P. The first term is 3.0103 dB a
   --  power of two; the second comes from the table, by the eight
   --  bits below the top one.
   function Centi_dB (P : Power) return Centi_Bel is
      E     : Natural range 0 .. 46 := 0;
      Top   : Power := P;
      Below : Long_Long_Integer range 0 .. 2**54;
      Index : Log_Index;
   begin
      if P <= 1 then
         return 0;
      end if;
      for K in 1 .. 46 loop
         exit when Top < 2;
         Top := Top / 2;
         E := K;
      end loop;
      --  The eight bits below the top one, as 0 .. 255
      if E >= 8 then
         Below := P / 2**(E - 8);
      else
         Below := P * 2**(8 - E);
      end if;
      Index := Log_Index (Long_Long_Integer'Max
                            (0, Long_Long_Integer'Min (255, Below - 256)));
      return (30_103 * E + 50) / 100 + Log_Fraction (Index);
   end Centi_dB;
end Keel.Audio.Level;
