--  SPDX-License-Identifier: Apache-2.0
with Keel.Drivers;  use Keel.Drivers;
with Uptime;

package body Sampler
  with SPARK_Mode
is
   --  Milliseconds from Since to Now, both on a clock that wraps at
   --  2**31: the difference modulo the wrap
   function Elapsed (Now, Since : Natural) return Natural is
     (Natural ((Long_Long_Integer (Now) - Long_Long_Integer (Since))
               mod 2**31));

   procedure Begin_Measurement
     (S    : in out State;
      Port : in out Bus.Controller;
      Now  : Natural;
      Good : out Boolean)
   is
      Stat : Reading_Status;
   begin
      SHT.Start (S.Dev, Port, Stat);
      Good := Stat = Ok;
      S.Began := Now;
      S.Started := True;
   end Begin_Measurement;

   procedure Step
     (S    : in out State;
      Port : in out Bus.Controller;
      Q    : in out Rings.Ring)
   is
      Now  : constant Natural := Uptime.Ms;
      Age  : constant Natural := Elapsed (Now, S.Began);
      Good : Boolean;
   begin
      if SHT.Measuring (S.Dev) then
         if Age >= Give_Up_Ms then
            S.Restarts := S.Restarts + 1;
            Begin_Measurement (S, Port, Now, Good);
            if not Good then
               S.Rejected := S.Rejected + 1;
            end if;
         elsif Age >= Ready_Ms then
            declare
               T    : SHT.Centi_Celsius;
               RH   : SHT.Centi_Percent;
               Stat : Reading_Status;
            begin
               SHT.Collect (S.Dev, Port, T, RH, Stat);
               case Stat is
                  when Ok =>
                     if Rings.Is_Full (Q) then
                        S.Dropped := S.Dropped + 1;
                     else
                        Rings.Push (Q, (At_Ms => S.Began,
                                        T     => T,
                                        RH    => RH));
                        S.Pushed := S.Pushed + 1;
                     end if;
                  when Not_Ready =>
                     null;
                  when others =>
                     S.Rejected := S.Rejected + 1;
               end case;
            end;
         end if;
      elsif not S.Started or else Age >= Period_Ms then
         Begin_Measurement (S, Port, Now, Good);
         if not Good then
            S.Rejected := S.Rejected + 1;
         end if;
      end if;
   end Step;
end Sampler;
