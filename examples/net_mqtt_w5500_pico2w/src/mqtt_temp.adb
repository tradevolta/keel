--  SPDX-License-Identifier: Apache-2.0
--  Experimental: a Pico 2 W with a W5500 publishes the RP2350's own
--  temperature over MQTT every 10 s, QoS 1, as CBOR {"t": hundredths
--  of a degree, "n": count}, to topic keel/pico2w/temp. It connects
--  to the broker again whenever the link, the TCP connection or the
--  MQTT session fails. Addresses are constants below; change them for
--  your network. Everything is printed on Keel.Trace.
with Keel;              use type Keel.Status;
with Keel.ADC;          use Keel.ADC;
with Keel.ADC.RP2350;   use Keel.ADC.RP2350;
with Keel.Clock;
with Keel.Clock.RP2350; use Keel.Clock.RP2350;
with Keel.GPIO;         use Keel.GPIO;
with Keel.GPIO.RP2350;  use Keel.GPIO.RP2350;
with Keel.Time;         use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.Device;
with Keel.Net;          use Keel.Net;
with Keel.Net.W5500;
with Keel.Net.TCP_Streams;
with Keel.Net.Backend;
with Interfaces;
with Keel.Net.MQTT;     use Keel.Net.MQTT;
with Keel.CBOR;
with Rig;

procedure Mqtt_Temp is
   use type Keel.Device.Status;
   use type Keel.Net.Backend.Socket_State;
   package Streams renames Keel.Net.TCP_Streams;

   --  A locally administered MAC address (IEEE 802: bit 1 of the
   --  first byte set); give each board its own
   MAC : constant Keel.Net.W5500.MAC_Address :=
     [16#02#, 16#4B#, 16#45#, 16#45#, 16#4C#, 16#01#];
   Me : constant Settings :=
     (Mode => Static, Address => [192, 168, 1, 50],
      Netmask => [255, 255, 255, 0], Gateway => [192, 168, 1, 1],
      DNS => [192, 168, 1, 1]);
   Broker : constant IPv4_Address := [192, 168, 1, 10];
   Broker_Port : constant := 1883;
   Topic : constant String := "keel/pico2w/temp";

   Stat : Keel.Status;
   DS : Keel.Device.Status;
   St : Net_Status;
   PLL : Keel.Clock.PLL_Config;
   Found : Boolean;
   Value : Code;
   Count : Natural := 0;
   Next_Reading, Retry_At : Time := 0;
   Payload : Byte_Array (0 .. 31) := [others => 0];
   E : Keel.CBOR.Encoder;

   procedure Halt (What : String) is
   begin
      Keel.Trace.Put_Line (What);
      loop
         null;
      end loop;
   end Halt;

   function Now return Time renames Keel.Time.Bare.Clock;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Stat);
   Keel.Time.Bare.Start (Crystal);
   Keel.GPIO.RP2350.Enable;

   --  The temperature sensor: clk_adc at 48 MHz from pll_usb
   Keel.Clock.Solve (PLL_SYS, Crystal, 48_000_000, False, PLL, Found);
   Start_ADC_Clock (PLL, Stat);
   Enable (Stat);
   Claim (Temperature_Sensor, Stat);
   if Stat /= Keel.Ok then
      Halt ("ADC: " & Stat'Image);
   end if;

   --  RSTn low for at least 500 us, then 1 ms for the PLL to lock
   --  (W5500 datasheet, reset timing: TRC, TPL)
   Claim (Rig.Reset, (Initial => Low, others => <>), Stat);
   Keel.Time.Bare.Wait_Until (Now + Milliseconds (1));
   Set (Rig.Reset, High);
   Keel.Time.Bare.Wait_Until (Now + Milliseconds (2));

   --  SPI0, mode 0, 20 MHz (the W5500 takes up to 80 MHz; jumper
   --  wires on a bench do not)
   Rig.SPI.Open (Rig.SPI.SPI0, SCK => 18, TX => 19, RX => 16, Stat => Stat);
   Rig.SPI.Attach (Rig.Chip, (Mode => 0, Max_Rate => 20_000_000), Stat);
   Rig.On_Spi.Open
     (Rig.Handle,
      (Chip_Select_Line => 17, Clock_Frequency => 20_000_000, others => <>),
      DS);
   if DS /= Keel.Device.Ok then
      Halt ("SPI: " & DS'Image);
   end if;

   Keel.Net.W5500.Set_Hardware_Address (Rig.Net, MAC, St);
   Rig.Net.Open (Me, St);
   if St /= Ok then
      Halt ("W5500: " & St'Image);
   end if;
   Keel.Trace.Put_Line ("W5500 up");

   loop
      Rig.Net.Poll (Now, St);

      if Link_State_Of (Rig.Net) /= Address_Ready then
         null;                                    --  cable out
      elsif Streams.State_Of (Rig.Stream) = Keel.Net.Backend.Closed
        and then Now >= Retry_At
      then
         Streams.Open (Rig.Stream, Rig.Rx'Access, Rig.Tx'Access, St);
         Streams.Connect (Rig.Stream, Broker, Broker_Port, St);
         Keel.Trace.Put_Line ("TCP connect: " & St'Image);
      elsif Rig.Stream.Is_Open
        and then State_Of (Rig.Client) in Disconnected | Failed
      then
         Connect (Rig.Client, Rig.Stream, "keel-pico2w",
                  (Keep_Alive_S => 60, others => <>), Now, St);
         Keel.Trace.Put_Line ("MQTT connect: " & St'Image);
      end if;

      if State_Of (Rig.Client) in Connecting | Connected then
         Step (Rig.Client, Rig.Stream, Now, St);
         if St not in Ok | Would_Block then
            Keel.Trace.Put_Line ("MQTT: " & St'Image);
         end if;
      end if;

      --  A failed session or connection: close the stream, wait 5 s
      if (State_Of (Rig.Client) = Failed
          or else Streams.State_Of (Rig.Stream) = Keel.Net.Backend.Failed)
        and then Streams.State_Of (Rig.Stream) /= Keel.Net.Backend.Closed
      then
         Streams.Close (Rig.Stream, St);
         Retry_At := Now + Milliseconds (5_000);
      end if;

      if State_Of (Rig.Client) = Connected and then Now >= Next_Reading then
         Read (Temperature_Sensor, Value, Stat);
         Count := Count + 1;
         Keel.CBOR.Start (E);
         Keel.CBOR.Put_Map_Head (E, Payload, 2);
         Keel.CBOR.Put_Text (E, Payload, "t");
         Keel.CBOR.Put_Integer
           (E, Payload, Long_Long_Integer
              (Float (Temperature (Sensor, To_Volts (Converter, Value)))
               * 100.0));
         Keel.CBOR.Put_Text (E, Payload, "n");
         Keel.CBOR.Put_Unsigned
           (E, Payload, Interfaces.Unsigned_64 (Count));
         Publish (Rig.Client, Rig.Stream, Topic,
                  Payload (0 .. Keel.CBOR.Length_Of (E) - 1),
                  At_Least_Once, False, Now, St);
         Keel.Trace.Put_Line ("publish" & Count'Image & ": " & St'Image);
         Next_Reading := Now + Milliseconds (10_000);
      end if;
   end loop;
end Mqtt_Temp;
