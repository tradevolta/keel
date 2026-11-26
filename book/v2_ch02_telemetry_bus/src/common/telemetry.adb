--  SPDX-License-Identifier: Apache-2.0
package body Telemetry is
   use type Keel.Bus.CAN.Byte;

   --  Byte N of V, counting from the least significant
   function Part (V : Natural; N : Natural) return Byte is
     (Byte (V / 256**N mod 256));

   function Sensor_Frame (From : Node_Number; S : Sensors) return Frame
   is
      T : constant Natural := (if S.Centi_C < 0
                               then S.Centi_C + 65_536 else S.Centi_C);
   begin
      return (Id     => Std (Sensor_Base + From),
              Remote => False,
              Length => 8,
              Data   => [Part (T, 0), Part (T, 1),
                         Part (S.Centi_RH, 0), Part (S.Centi_RH, 1),
                         Part (S.Pascals, 0), Part (S.Pascals, 1),
                         Part (S.Pascals, 2),
                         Byte (Source'Pos (S.From) * 16 + S.Sequence)]);
   end Sensor_Frame;

   function Heartbeat_Frame
     (From : Node_Number; H : Heartbeat) return Frame is
     ((Id     => Std (Heartbeat_Base + From),
       Remote => False,
       Length => 8,
       Data   => [Byte (Error_State'Pos (H.State)),
                  Byte (H.TEC), Byte (H.REC),
                  Part (H.Uptime_Ms, 0), Part (H.Uptime_Ms, 1),
                  Part (H.Uptime_Ms, 2), Part (H.Uptime_Ms, 3),
                  Byte (H.Sequence)]));

   function Kind_Of (F : Frame) return Kind is
   begin
      if F.Id.Kind /= Standard_Format or else F.Remote
        or else F.Length /= 8
      then
         return Other_Kind;
      elsif F.Id.Base in Sensor_Base + 1 .. Sensor_Base + 15 then
         return Sensor_Kind;
      elsif F.Id.Base in Heartbeat_Base + 1 .. Heartbeat_Base + 15 then
         return Heartbeat_Kind;
      else
         return Other_Kind;
      end if;
   end Kind_Of;

   function Node_Of (F : Frame) return Node_Number is
     (F.Id.Base mod 16);

   function Value (F : Frame; First, Count : Natural) return Natural is
      V : Natural := 0;
   begin
      for I in reverse First .. First + Count - 1 loop
         V := V * 256 + Natural (F.Data (I));
      end loop;
      return V;
   end Value;

   function To_Sensors (F : Frame) return Sensors is
      T : constant Natural := Value (F, 0, 2);
      S : constant Natural := Natural (F.Data (7)) / 16;
   begin
      return (Centi_C  => (if T >= 32_768 then T - 65_536 else T),
              Centi_RH => Value (F, 2, 2),
              Pascals  => Value (F, 4, 3),
              From     => (if S <= Source'Pos (Source'Last)
                           then Source'Val (S) else None),
              Sequence => Natural (F.Data (7)) mod 16);
   end To_Sensors;

   function To_Heartbeat (F : Frame) return Heartbeat is
      S : constant Natural := Natural (F.Data (0));
   begin
      return (State     => (if S <= 2 then Error_State'Val (S)
                            else Bus_Off),
              TEC       => Natural (F.Data (1)),
              REC       => Natural (F.Data (2)),
              Uptime_Ms => Value (F, 3, 3)
                           + Natural (F.Data (6) mod 128) * 2**24,
              Sequence  => Natural (F.Data (7)));
   end To_Heartbeat;
end Telemetry;
