--  SPDX-License-Identifier: Apache-2.0
--  Experimental: a Pico 2 W joins Wi-Fi, takes a DHCP address, and
--  publishes the RP2350 temperature over MQTT 3.1.1 QoS 1 on TLS.
--  Change SSID, Key, Broker and CA_PEM for your network. Progress is
--  printed on Keel.Trace. Certificate failures stop the handshake.
with Keel;              use type Keel.Status;
with Keel.ADC;          use Keel.ADC;
with Keel.ADC.RP2350;   use Keel.ADC.RP2350;
with Keel.Clock;
with Keel.Clock.RP2350; use Keel.Clock.RP2350;
with Keel.GPIO.RP2350;
with Keel.Time;         use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;
with Keel.Net;          use Keel.Net;
with Keel.Net.CYW43;
with Keel.Net.LWIP;
with Keel.Net.TCP_Streams;
with Keel.Net.TLS_State;
with Keel.Net.Backend;
with Keel.Net.TLS;
with Keel.Net.MQTT;     use Keel.Net.MQTT;
with Keel.CBOR;
with Interfaces;
with Rig;

procedure Mqtt_Tls is
   use type Keel.Net.Backend.Socket_State;
   use type Keel.Net.TLS_State.TLS_State;
   use type Interfaces.Unsigned_8;
   package Streams renames Keel.Net.TCP_Streams;

   SSID : constant String := "keel";
   Key  : constant String := "change-me";
   Broker : constant IPv4_Address := [192, 168, 1, 10];
   Broker_Port : constant := 8883;
   Hostname : constant String := "mosquitto.local";
   Topic : constant String := "keel/pico2w/temp";

   --  Replace with your broker CA in PEM
   CA_PEM : constant String :=
     "-----BEGIN CERTIFICATE-----" & ASCII.LF
     & "MIIBplaceholderReplaceWithYourBrokerCaPem========" & ASCII.LF
     & "-----END CERTIFICATE-----" & ASCII.LF;

   Stat : Keel.Status;
   St   : Net_Status;
   PLL  : Keel.Clock.PLL_Config;
   Found : Boolean;
   Value : Code;
   Count : Natural := 0;
   Next_Reading, Retry_At : Time := 0;
   Payload : Byte_Array (0 .. 31) := [others => 0];
   E : Keel.CBOR.Encoder;
   HS : Net_Status;

   procedure Halt (What : String) is
   begin
      Keel.Trace.Put_Line (What);
      loop
         null;
      end loop;
   end Halt;

   function Now return Time renames Keel.Time.Bare.Clock;

   function Bytes (S : String) return Byte_Array is
      R : Byte_Array (0 .. S'Length - 1);
   begin
      for I in S'Range loop
         R (I - S'First) := Character'Pos (S (I));
      end loop;
      return R;
   end Bytes;
begin
   Keel.Trace.Initialize;
   Start_Crystal (Stat);
   Keel.Time.Bare.Start (Crystal);
   Keel.GPIO.RP2350.Enable;

   Keel.Clock.Solve (PLL_SYS, Crystal, 48_000_000, False, PLL, Found);
   Start_ADC_Clock (PLL, Stat);
   Enable (Stat);
   Claim (Temperature_Sensor, Stat);
   if Stat /= Keel.Ok then
      Halt ("ADC: " & Stat'Image);
   end if;

   Keel.Net.CYW43.Open (Rig.Link, St);
   if St /= Ok then
      Halt ("CYW43: " & St'Image);
   end if;
   Keel.Trace.Put_Line ("CYW43 up");
   Keel.Net.CYW43.Join (Rig.Link, SSID, Key, St);
   if St /= Ok then
      Halt ("Join: " & St'Image);
   end if;
   loop
      Keel.Net.CYW43.Service (Rig.Link, St);
      exit when Rig.Link.Is_Up or else Keel.Net.CYW43.Join_Failed (Rig.Link);
   end loop;
   if not Rig.Link.Is_Up then
      Halt ("Wi-Fi join failed");
   end if;
   Keel.Trace.Put_Line ("Wi-Fi associated");

   Keel.Net.LWIP.Seed (16#C0FFEE01#);
   Rig.Net.Open ((Mode => DHCP, others => <>), St);
   if St /= Ok then
      Halt ("lwIP: " & St'Image);
   end if;
   loop
      Rig.Net.Poll (Now, St);
      exit when Link_State_Of (Rig.Net) = Address_Ready;
   end loop;
   Keel.Trace.Put_Line ("DHCP address ready");

   loop
      Rig.Net.Poll (Now, St);

      if Link_State_Of (Rig.Net) /= Address_Ready then
         null;
      elsif Streams.State_Of (Rig.Stream) = Keel.Net.Backend.Closed
        and then Now >= Retry_At
      then
         Streams.Open (Rig.Stream, Rig.Rx'Access, Rig.Tx'Access, St);
         Streams.Connect (Rig.Stream, Broker, Broker_Port, St);
         Keel.Trace.Put_Line ("TCP connect: " & St'Image);
      elsif Rig.Stream.Is_Open
        and then Keel.Net.TLS.State_Of (Rig.TLS) = Keel.Net.TLS.Closed
      then
         Keel.Net.TLS.Open
           (Rig.TLS, Hostname, Bytes (CA_PEM),
            (Verify  => Keel.Net.TLS.Verify_Required,
             Entropy => Rig.Entropy'Access,
             Clock   => null,
             others  => <>),
            St);
         Keel.Trace.Put_Line ("TLS open: " & St'Image);
      elsif Keel.Net.TLS.State_Of (Rig.TLS) = Keel.Net.TLS.Handshaking then
         Keel.Net.TLS.Handshake (Rig.TLS, HS);
         if HS = Security_Error then
            Keel.Trace.Put_Line ("TLS certificate rejected");
            Keel.Net.TLS.Close (Rig.TLS, St);
            Streams.Close (Rig.Stream, St);
            Retry_At := Now + Milliseconds (5_000);
         end if;
      elsif Keel.Net.TLS.State_Of (Rig.TLS) = Keel.Net.TLS.Connected
        and then State_Of (Rig.Client) in Disconnected | Failed
      then
         Connect (Rig.Client, Rig.TLS, "keel-pico2w",
                  (Keep_Alive_S => 60, others => <>), Now, St);
         Keel.Trace.Put_Line ("MQTT connect: " & St'Image);
      end if;

      if State_Of (Rig.Client) in Connecting | Connected then
         Step (Rig.Client, Rig.TLS, Now, St);
         if St not in Ok | Would_Block then
            Keel.Trace.Put_Line ("MQTT: " & St'Image);
         end if;
      end if;

      if (State_Of (Rig.Client) = Failed
          or else Streams.State_Of (Rig.Stream) = Keel.Net.Backend.Failed)
        and then Streams.State_Of (Rig.Stream) /= Keel.Net.Backend.Closed
      then
         if Keel.Net.TLS.Is_Open (Rig.TLS) then
            Keel.Net.TLS.Close (Rig.TLS, St);
         end if;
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
         Publish (Rig.Client, Rig.TLS, Topic,
                  Payload (0 .. Keel.CBOR.Length_Of (E) - 1),
                  At_Least_Once, False, Now, St);
         Keel.Trace.Put_Line ("publish" & Count'Image & ": " & St'Image);
         Next_Reading := Now + Milliseconds (10_000);
      end if;
   end loop;
end Mqtt_Tls;
