--  SPDX-License-Identifier: Apache-2.0
--  Keel.Device (experimental) on the host: pins opened on a fake
--  controller, misuse reported as Status, a view through
--  Keel.GPIO.Lines, the button's nanoFramework events on scripted
--  timelines, and the LED's blink.
with Ada.Text_IO;      use Ada.Text_IO;
with Ada.Command_Line;
with Keel.GPIO;        use Keel.GPIO;
with Keel.GPIO.Lines;
with Keel.Time;        use Keel.Time;
with Keel.Device;      use Keel.Device;
with Keel.Device.GPIO; use Keel.Device.GPIO;
with Keel.Device.GPIO.Fake;
with Keel.Device.GPIO.Lines_View;
with Keel.Device.Button;      use Keel.Device.Button;
with Keel.Device.Button.Base;
with Keel.Device.Button.GPIO;
with Keel.Device.LED;
with Keel.Device.LED.GPIO;
with Keel.Bus.I2C;
with Keel.Device.GPIO.MCP23017;
with Fake_I2C;
with Bus_Tests;
with Sensor_Tests;
with Driver_Tests;
with Held_Tests;
with Interfaces; use type Interfaces.Unsigned_8;

use type Keel.Bus.I2C.Status;

procedure Device_Host is
   package Fake_Bus is
     new Keel.Bus.I2C.Controller_Signature
       (Fake_I2C.Controller, Fake_I2C.Write, Fake_I2C.Read,
        Fake_I2C.Write_Read);
   package Expander is
     new Keel.Device.GPIO.MCP23017 (Fake_Bus);

   Failures : Natural := 0;

   procedure Check (Name : String; OK : Boolean) is
   begin
      Put_Line ((if OK then "ok:   " else "FAIL: ") & Name);
      if not OK then
         Failures := Failures + 1;
      end if;
   end Check;

   function Ms (N : Natural) return Time is (Time (N) * 1_000);

   function Only (E : Event_Set; K : Event_Kind) return Boolean is
     (for all J in Event_Kind => E (J) = (J = K));

   Stat  : Status;
   Value : Pin_Value;
begin
   --  Controller and pins
   declare
      C     : aliased Keel.Device.GPIO.Fake.Controller (Last => 29);
      Led   : GPIO_Pin;
      Again : GPIO_Pin;
      Btn   : GPIO_Pin;
   begin
      Check ("Pin_Count 30", C.Pin_Count = 30);
      Write (Led, High, Stat);
      Check ("Write before Open_Pin -> Not_Open", Stat = Not_Open);
      Open_Pin (C, 15, Output, Led, Stat, Initial => High);
      Check ("Open_Pin 15 Output -> Ok", Stat = Ok);
      Check ("starts at Initial High", C.Output_Level (15) = High);
      Check ("Is_Pin_Open 15", C.Is_Pin_Open (15));
      Check ("Pin_Number_Of 15", Pin_Number_Of (Led) = 15);
      Check ("Pin_Mode_Of Output", Pin_Mode_Of (Led) = Output);
      Open_Pin (C, 15, Input, Again, Stat);
      Check ("pin 15 again -> In_Use", Stat = In_Use);
      Check ("second handle not open", not Is_Open (Again));
      Open_Pin (C, 16, Input, Led, Stat);
      Check ("open handle reopened -> In_Use", Stat = In_Use);
      Check ("handle still on pin 15", Pin_Number_Of (Led) = 15);
      Open_Pin (C, 30, Input, Again, Stat);
      Check ("pin 30 of 30 -> Invalid_Config", Stat = Invalid_Config);
      Toggle (Led, Stat);
      Check ("Toggle -> Low",
             Stat = Ok and then C.Output_Level (15) = Low);
      Read (Led, Value, Stat);
      Check ("Read an output: its level",
             Stat = Ok and then Value = Low);

      Open_Pin (C, 16, Input_Pull_Up, Btn, Stat);
      Check ("Open_Pin 16 Input_Pull_Up -> Ok", Stat = Ok);
      Read (Btn, Value, Stat);
      Check ("undriven pull-up reads High", Value = High);
      C.Drive (16, Low);
      Read (Btn, Value, Stat);
      Check ("driven Low reads Low", Value = Low);
      Write (Btn, High, Stat);
      Check ("Write an input -> Not_Supported", Stat = Not_Supported);
      Toggle (Btn, Stat);
      Check ("Toggle an input -> Not_Supported",
             Stat = Not_Supported);

      C.Fail_Next (Io_Error);
      Read (Btn, Value, Stat);
      Check ("provider failure -> Io_Error", Stat = Io_Error);

      Close_Pin (Led, Stat);
      Check ("Close_Pin -> Ok", Stat = Ok and then not Is_Open (Led));
      Close_Pin (Led, Stat);
      Check ("Close_Pin twice -> Not_Open", Stat = Not_Open);
      Open_Pin (C, 15, Output, Again, Stat);
      Check ("pin 15 after Close_Pin -> Ok", Stat = Ok);

      C.Refuse (Input_Pull_Down);
      Check ("refused mode unsupported",
             not C.Is_Pin_Mode_Supported (3, Input_Pull_Down));
      Open_Pin (C, 3, Input_Pull_Down, Led, Stat);
      Check ("refused mode -> Not_Supported", Stat = Not_Supported);

      Open_Pin (C, 4, Output_Open_Drain, Led, Stat, Initial => High);
      Read (Led, Value, Stat);
      Check ("open drain released reads High", Value = High);
      C.Drive (4, Low);
      Read (Led, Value, Stat);
      Check ("open drain held Low outside reads Low", Value = Low);
   end;

   --  A pin through Keel.GPIO.Lines
   declare
      C   : aliased Keel.Device.GPIO.Fake.Controller (Last => 7);
      Pin : aliased GPIO_Pin;
      In_Pin : aliased GPIO_Pin;
      Out_View : Keel.Device.GPIO.Lines_View.Output_View (Pin'Access);
      In_View  : Keel.Device.GPIO.Lines_View.Input_View
                   (In_Pin'Access);

      procedure Light (L : in out Keel.GPIO.Lines.Output_Line'Class) is
      begin
         L.Set (High);
      end Light;
   begin
      Light (Out_View);
      Check ("view of a closed pin: Not_Open kept",
             Out_View.Last_Status = Not_Open);
      Open_Pin (C, 2, Output, Pin, Stat);
      Light (Out_View);
      Check ("Output_Line'Class Set: High",
             C.Output_Level (2) = High
               and then Out_View.Last_Status = Ok);
      Open_Pin (C, 3, Input, In_Pin, Stat);
      C.Drive (3, High);
      Check ("Input_Line Get: High", In_View.Get = High);
   end;

   --  Button.Base: nanoFramework's events, one timeline at a time
   declare
      S : Keel.Device.Button.Base.State;
      E : Event_Set;
      Cfg : constant Settings :=
        (Holding_Enabled => True, Double_Press_Enabled => True,
         others => <>);
      Plain : constant Settings := (others => <>);
      use Keel.Device.Button.Base;
   begin
      Reset (S, 0);
      Update (S, Plain, True, Ms (10), E);
      Check ("press -> Button_Down only", Only (E, Button_Down));
      Update (S, Plain, True, Ms (5_000), E);
      Check ("holding off: no Holding_Started", Is_Empty (E));
      Update (S, Plain, False, Ms (5_010), E);
      Check ("release -> Button_Up and Press",
             E = Event_Set'[Button_Up | Press => True,
                            others => False]);
      Update (S, Plain, True, Ms (5_100), E);
      Update (S, Plain, False, Ms (5_200), E);
      Check ("double press off: none",
             not E (Double_Press) and then E (Press));

      Reset (S, 0);
      Update (S, Cfg, True, Ms (10), E);
      Update (S, Cfg, True, Ms (2_009), E);
      Check ("held 1999 ms: nothing yet", Is_Empty (E));
      Update (S, Cfg, True, Ms (2_010), E);
      Check ("held 2 s -> Holding_Started", Only (E, Holding_Started));
      Check ("Is_Holding", Is_Holding (S));
      Update (S, Cfg, True, Ms (4_000), E);
      Check ("Holding_Started once", Is_Empty (E));
      Update (S, Cfg, False, Ms (4_100), E);
      Check ("release after hold: Up, Press, Holding_Completed",
             E = Event_Set'[Button_Up | Press
                            | Holding_Completed => True,
                  others => False]);

      Update (S, Cfg, True, Ms (4_200), E);
      Update (S, Cfg, False, Ms (4_300), E);
      Check ("quick press after hold -> Double_Press",
             E (Double_Press));
      Update (S, Cfg, True, Ms (4_400), E);
      Update (S, Cfg, False, Ms (4_500), E);
      Check ("third press starts again: no Double_Press",
             not E (Double_Press) and then E (Press));
      Update (S, Cfg, True, Ms (6_100), E);
      Update (S, Cfg, False, Ms (6_200), E);
      Check ("1.7 s later: no Double_Press", not E (Double_Press));
      Update (S, Cfg, True, Ms (6_300), E);
      Update (S, Cfg, False, Ms (7_700), E);
      Check ("1.5 s after the last release -> Double_Press",
             E (Double_Press));

      Reset (S, 0);
      Update (S, Cfg, True, Ms (10), E);
      Update (S, Cfg, False, Ms (3_000), E);
      Check ("late poll: Started and Completed together",
             E = Event_Set'[Holding_Started | Button_Up | Press
                  | Holding_Completed => True, others => False]);
   end;

   --  GpioButton on the fake: debounce and events from the pin
   declare
      C : aliased Keel.Device.GPIO.Fake.Controller (Last => 29);
      B : Keel.Device.Button.GPIO.GPIO_Button (Samples => 3);
      E : Event_Set;
      T : Time := 0;
      use Keel.Device.Button.GPIO;

      procedure Poll_At (Ms_Step : Natural) is
      begin
         T := T + Time_Span (Ms_Step) * 1_000;
         Poll (B, T, E, Stat);
      end Poll_At;
   begin
      Open (B, C, 16, 0, Stat,
            Config => (Double_Press_Enabled => True, others => <>));
      Check ("GpioButton Open -> Ok", Stat = Ok);
      Poll_At (5);
      Check ("released at rest: no events", Is_Empty (E));
      C.Drive (16, Low);
      Poll_At (5);
      C.Drive (16, High);
      Poll_At (5);
      Check ("one-poll bounce ignored",
             Is_Empty (E) and then not Is_Pressed (B));
      C.Drive (16, Low);
      Poll_At (5);
      Poll_At (5);
      Check ("two Low polls: not yet", Is_Empty (E));
      Poll_At (5);
      Check ("third Low poll -> Button_Down", Only (E, Button_Down));
      Check ("Is_Pressed", Is_Pressed (B));
      C.Drive (16, High);
      Poll_At (5);
      Poll_At (5);
      Poll_At (5);
      Check ("released -> Press",
             E (Press) and then not E (Double_Press));
      C.Drive (16, Low);
      for J in 1 .. 3 loop
         Poll_At (5);
      end loop;
      C.Drive (16, High);
      for J in 1 .. 3 loop
         Poll_At (5);
      end loop;
      Check ("second quick press -> Double_Press", E (Double_Press));

      C.Fail_Next (Io_Error);
      Poll_At (5);
      Check ("failed read: Io_Error, no events",
             Stat = Io_Error and then Is_Empty (E));

      declare
         Twin : Keel.Device.Button.GPIO.GPIO_Button;
      begin
         Open (Twin, C, 16, T, Stat);
         Check ("second button on pin 16 -> In_Use", Stat = In_Use);
         Open (Twin, C, 17, T, Stat, Mode => Output);
         Check ("button on an output -> Invalid_Config",
                Stat = Invalid_Config);
      end;
      Close (B, Stat);
      Check ("GpioButton Close -> Ok", Stat = Ok);
      Poll_At (5);
      Check ("poll after Close -> Not_Open", Stat = Not_Open);
   end;

   --  LED: blink logic, then a GPIO LED on the fake
   declare
      use Keel.Device.LED;
      Bl : Blinker;
   begin
      Start (Bl, 1_000, 30, 100);
      Check ("blink 30%: 300 on, 700 off",
             On_Time (Bl) = 300 and then Off_Time (Bl) = 700);
      Update (Bl, 399);
      Check ("still lit at 299 us", Is_Lit (Bl));
      Update (Bl, 400);
      Check ("dark at 300 us", not Is_Lit (Bl));
      Update (Bl, 1_150);
      Check ("late poll keeps cadence: lit from 1100",
             Is_Lit (Bl) and then Phase_Start (Bl) = 1_100);
      Update (Bl, 5_000);
      Check ("very late poll resyncs at the poll",
             not Is_Lit (Bl) and then Phase_Start (Bl) = 5_000);
      Start (Bl, 2, 1, 0);
      Check ("tiny period: phases at least 1 us",
             On_Time (Bl) = 1 and then Off_Time (Bl) = 1);
      Start (Bl, 3_600_000_000, 99, Max_Clock);
      Check ("longest period at Max_Clock: no overflow",
             On_Time (Bl) + Off_Time (Bl) = 3_600_000_000);
   end;

   declare
      C : aliased Keel.Device.GPIO.Fake.Controller (Last => 29);
      D : Keel.Device.LED.GPIO.GPIO_LED;
      use Keel.Device.LED.GPIO;
   begin
      On (D, Stat);
      Check ("LED On before Open -> Not_Open", Stat = Not_Open);
      Open (D, C, 15, Stat, Active => Active_Low);
      Check ("LED Open active low: dark is High",
             Stat = Ok and then C.Output_Level (15) = High);
      On (D, Stat);
      Check ("On drives Low",
             C.Output_Level (15) = Low and then Is_On (D));
      Toggle (D, Stat);
      Check ("Toggle: off", C.Output_Level (15) = High
             and then not Is_On (D));
      Blink (D, 1_000_000, 50, 0, Stat);
      Check ("Blink starts lit", Is_On (D) and then Is_Blinking (D));
      declare
         W : constant Natural := C.Writes (15);
      begin
         Update (D, 100_000, Stat);
         Check ("no change, no write", C.Writes (15) = W);
         Update (D, 500_000, Stat);
         Check ("half period: dark, one write",
                not Is_On (D) and then C.Writes (15) = W + 1);
      end;
      C.Fail_Next (Io_Error);
      Update (D, 1_000_000, Stat);
      Check ("failed write -> Io_Error, LED unchanged",
             Stat = Io_Error and then not Is_On (D));
      Update (D, 1_000_100, Stat);
      Check ("next Update retries", Stat = Ok and then Is_On (D));
      Stop (D, Stat);
      Check ("Stop: dark, not blinking",
             not Is_On (D) and then not Is_Blinking (D));
      On (D, Stat);
      Check ("On again: lit",
             Stat = Ok and then Is_On (D));
      Close (D, Stat);
      Check ("Close while lit: closed, dark, not blinking",
             Stat = Ok and then not Is_Open (D)
             and then not Is_On (D) and then not Is_Blinking (D));
   end;

   --  MCP23017: an address-bound expander behind a fake I2C bus
   declare
      B : aliased Fake_I2C.Controller;
      C : aliased Expander.Controller
        (Port => B'Access, Address => 16#20#);
      P0, P1, P8, P16 : GPIO_Pin;
      V : Pin_Value;
   begin
      Check ("MCP23017 Pin_Count 16", C.Pin_Count = 16);
      Check ("MCP23017 supports output",
             C.Is_Pin_Mode_Supported (0, Output));
      Check ("MCP23017 no pull-down",
             not C.Is_Pin_Mode_Supported (0, Input_Pull_Down));
      Check ("MCP23017 no open drain",
             not C.Is_Pin_Mode_Supported (0, Output_Open_Drain));

      Check ("MCP23017 reset: IODIRA all inputs",
             Fake_I2C.Register (B, 16#00#) = 16#FF#);
      Check ("MCP23017 reset: IODIRB all inputs",
             Fake_I2C.Register (B, 16#01#) = 16#FF#);
      Fake_I2C.Set_Register (B, 16#0C#, 16#FF#);  --  GPPUA all pull-ups

      Open_Pin (C, 0, Output, P0, Stat, Initial => High, Slew => Slow);
      Check ("MCP23017 open output 0 -> Ok", Stat = Ok);
      Check ("MCP23017 open output leaves GPPUA alone",
             Fake_I2C.Register (B, 16#0C#) = 16#FF#);
      Check ("MCP23017 IODIRA bit 0 is output",
             (Fake_I2C.Register (B, 16#00#) and 1) = 0);
      Check ("MCP23017 OLATA bit 0 starts High",
             (Fake_I2C.Register (B, 16#14#) and 1) = 1);
      Write (P0, Low, Stat);
      Check ("MCP23017 write output Low",
             Stat = Ok and then (Fake_I2C.Register (B, 16#14#) and 1) = 0);
      Read (P0, V, Stat);
      Check ("MCP23017 read output Low",
             Stat = Ok and then V = Low);

      Open_Pin (C, 8, Input_Pull_Up, P8, Stat,
                Initial => Low, Slew => Slow);
      Check ("MCP23017 open input 8 pull-up -> Ok", Stat = Ok);
      Check ("MCP23017 IODIRB bit 0 is input",
             (Fake_I2C.Register (B, 16#01#) and 1) = 1);
      Check ("MCP23017 GPPUB bit 0 is pull-up",
             (Fake_I2C.Register (B, 16#0D#) and 1) = 1);
      Fake_I2C.Set_Register (B, 16#13#, 1);
      Read (P8, V, Stat);
      Check ("MCP23017 read input High",
             Stat = Ok and then V = High);
      Write (P8, High, Stat);
      Check ("MCP23017 write input -> Not_Supported",
             Stat = Not_Supported);

      Open_Pin (C, 1, Input_Pull_Down, P1, Stat,
                Initial => Low, Slew => Slow);
      Check ("MCP23017 pull-down -> Not_Supported",
             Stat = Not_Supported);
      Open_Pin (C, 16, Output, P16, Stat, Initial => Low, Slew => Slow);
      Check ("MCP23017 pin 16 -> Invalid_Config",
             Stat = Invalid_Config);

      Fake_I2C.Fail_Next (B, Keel.Bus.I2C.Bus_Stuck);
      Write (P0, High, Stat);
      Check ("MCP23017 bus failure -> Io_Error",
             Stat = Io_Error
             and then C.Last_Bus_Status = Keel.Bus.I2C.Bus_Stuck);
      Write (P0, High, Stat);
      Check ("MCP23017 next write resyncs", Stat = Ok);

      Close_Pin (P0, Stat);
      Check ("MCP23017 close output -> Ok",
             Stat = Ok and then not C.Is_Pin_Open (0));
      Check ("MCP23017 close releases IODIRA bit 0",
             (Fake_I2C.Register (B, 16#00#) and 1) = 1);
      Close_Pin (P0, Stat);
      Check ("MCP23017 close twice -> Not_Open", Stat = Not_Open);
   end;

   --  MCP23017: a failed output open leaves no driven, unowned pin,
   --  and a failed input read invalidates the shadows
   declare
      B : aliased Fake_I2C.Controller;
      C : aliased Expander.Controller
        (Port => B'Access, Address => 16#20#);
      P0, P1, P8 : GPIO_Pin;
      V : Pin_Value;
   begin
      --  First open: 6 sync reads, the OLATA write, then the IODIRA
      --  write, which fails here
      Fake_I2C.Fail_After (B, 7, Keel.Bus.I2C.Bus_Stuck);
      Open_Pin (C, 0, Output, P0, Stat, Initial => High, Slew => Slow);
      Check ("MCP23017 open output, IODIR write fails -> Io_Error",
             Stat = Io_Error);
      Check ("MCP23017 failed open: pin 0 not open",
             not C.Is_Pin_Open (0) and then not Is_Open (P0));
      Check ("MCP23017 failed open: IODIRA bit 0 still input",
             (Fake_I2C.Register (B, 16#00#) and 1) = 1);
      Check ("MCP23017 failed open: OLATA write went through first",
             (Fake_I2C.Register (B, 16#14#) and 1) = 1);

      Open_Pin (C, 0, Output, P0, Stat, Initial => High, Slew => Slow);
      Check ("MCP23017 retry open output 0 -> Ok",
             Stat = Ok and then (Fake_I2C.Register (B, 16#00#) and 1) = 0);
      Open_Pin (C, 1, Output, P1, Stat, Initial => Low, Slew => Slow);
      Check ("MCP23017 open output 1 -> Ok", Stat = Ok);
      Open_Pin (C, 8, Input, P8, Stat, Initial => Low, Slew => Slow);
      Check ("MCP23017 open input 8 -> Ok", Stat = Ok);

      --  Another master sets OLATA bit 1 behind the shadow's back
      Fake_I2C.Set_Register
        (B, 16#14#, Fake_I2C.Register (B, 16#14#) or 2);
      Fake_I2C.Fail_Next (B, Keel.Bus.I2C.No_Device);
      Read (P8, V, Stat);
      Check ("MCP23017 failed input read -> Io_Error", Stat = Io_Error);
      Write (P0, Low, Stat);
      Check ("MCP23017 write after failed read resyncs OLATA",
             Stat = Ok and then (Fake_I2C.Register (B, 16#14#) and 2) = 2);
   end;

   Bus_Tests (Failures);
   Sensor_Tests (Failures);
   Driver_Tests.Run (Failures);
   Held_Tests.Run (Failures);

   if Failures = 0 then
      Put_Line ("device_host: all passed");
   else
      Put_Line ("device_host:" & Failures'Image & " failed");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Device_Host;
