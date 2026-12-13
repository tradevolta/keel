--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.MPU6050
  with SPARK_Mode
is
   function Decode
     (B : Burst; A : Accelerometer_Range; G : Gyroscope_Range;
      Gyro_Bias : Vector) return Reading
   is
   begin
      return
        (Acceleration =>
           (X => To_Milli_G (Raw_At (B, 0), A),
            Y => To_Milli_G (Raw_At (B, 1), A),
            Z => To_Milli_G (Raw_At (B, 2), A)),
         Temperature => To_Centi_Celsius (Raw_At (B, 3)),
         Rotation =>
           (X => To_Milli_Dps (Less_Bias (Raw_At (B, 4), Gyro_Bias.X), G),
            Y => To_Milli_Dps (Less_Bias (Raw_At (B, 5), Gyro_Bias.Y), G),
            Z => To_Milli_Dps (Less_Bias (Raw_At (B, 6), Gyro_Bias.Z),
                               G)));
   end Decode;
end Keel.Device.MPU6050;
