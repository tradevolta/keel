# Your own application crate

This recipe makes a new Alire crate, outside the Keel repository, that
uses Keel: a BME280 temperature sensor and an LED that lights when it's
warm. It is the starting point for any application of your own.

## 1. Lay out the folders

Keel isn't in the Alire community index yet, so your crate uses a clone
of the repository through **path pins**. Put the clone next to your
crate:

```text
projects/
├── keel/        git clone https://github.com/tradevolta/keel
└── my_app/      your crate
```

```sh
mkdir projects && cd projects
git clone https://github.com/tradevolta/keel
cd keel && git checkout v0.7.0 && cd ..    # build against a release
alr init --bin my_app
cd my_app
```

`alr init` asks a few questions and makes `alire.toml`, `my_app.gpr`
and `src/my_app.adb`. Replace all three with the files below. (You can
delete the `share/` folder it makes.)

## 2. `alire.toml`

```toml title="alire.toml"
name = "my_app"
description = "My first Keel application"
version = "0.1.0-dev"
authors = ["Your Name"]
licenses = "Apache-2.0"

executables = ["my_app"]

[[depends-on]]
gnat_arm_elf = "=16.1.0"
light_rp2350 = "=16.0.0"
keel_core = "*"
keel_drivers = "*"
keel_rp2350 = "*"
keel_rp2350_svd = "*"

# Keel isn't in the Alire index yet: use a clone next to this crate
[[pins]]
keel_core = { path = "../keel/crates/keel_core" }
keel_drivers = { path = "../keel/crates/keel_drivers" }
keel_rp2350 = { path = "../keel/crates/keel_rp2350" }
keel_rp2350_svd = { path = "../keel/crates/keel_rp2350_svd" }

[configuration.values]
light_rp2350.Board = "rpi_pico2"
keel_rp2350.Startup = "keel"
```

- `gnat_arm_elf` and `light_rp2350` choose the cross compiler and the
  runtime. For the NUCLEO, see
  [Boards and project setup](../concepts/boards.md#the-nucleo-g474re-stm32g474).
- One `depends-on` line and one pin per Keel crate you use. Add
  `keel_fs`, `keel_cli`, `keel_log` or `keel_ui` the same way when you
  need them.

## 3. `my_app.gpr`

```ada title="my_app.gpr"
with "config/my_app_config.gpr";
with "runtime_build.gpr";
with "keel_core.gpr";
with "keel_drivers.gpr";
with "keel_rp2350.gpr";
with "keel_rp2350_svd.gpr";

project My_App is
   for Target use Runtime_Build'Target;
   for Runtime ("Ada") use Runtime_Build'Runtime ("Ada");

   for Source_Dirs use ("src/", "config/");
   for Object_Dir use "obj/" & My_App_Config.Build_Profile;
   for Create_Missing_Dirs use "True";
   for Exec_Dir use "bin";
   for Main use ("my_app.adb");

   package Compiler is
      for Default_Switches ("Ada") use
        My_App_Config.Ada_Compiler_Switches &
        ("-gnat2022", "-ffunction-sections", "-fdata-sections");
   end Compiler;

   package Linker is
      for Switches ("Ada") use
        Keel_RP2350.Linker_Switches & ("-Wl,--gc-sections");
   end Linker;
end My_App;
```

## 4. `src/my_app.adb`

```ada title="src/my_app.adb"
--  My first Keel application: a BME280 on I2C0 (SDA GP4, SCL GP5)
--  and an LED on GP15 that lights while it's warmer than 25 C.
with Keel;                use type Keel.Status;
with Keel.Bus.I2C;        use Keel.Bus.I2C;
with Keel.Bus.I2C.RP2350; use Keel.Bus.I2C.RP2350;
with Keel.Clock.RP2350;
with Keel.Drivers;        use Keel.Drivers;
with Keel.Drivers.BME280; use Keel.Drivers.BME280;
with Keel.Drivers.BME280.I2C;
with Keel.GPIO;           use Keel.GPIO;
with Keel.GPIO.RP2350;
with Keel.Time;           use Keel.Time;
with Keel.Time.Bare;
with Keel.Trace;

procedure My_App is
   package Port is new Controller_Signature
     (Controller, Keel.Bus.I2C.RP2350.Write, Keel.Bus.I2C.RP2350.Read,
      Keel.Bus.I2C.RP2350.Write_Read);
   package BME is new Keel.Drivers.BME280.I2C (Port);

   Warm   : constant := 2_500;   --  hundredths of a degree
   Bus    : Controller (I2C0);
   Sensor : BME.Device;
   LED    : Keel.GPIO.RP2350.Output_Pin (15);
   Stat   : Keel.Status;
   RStat  : Reading_Status;
   R      : Reading;
begin
   Keel.Trace.Initialize;
   Keel.Clock.RP2350.Start_Crystal (Stat);
   Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);
   Keel.GPIO.RP2350.Enable;
   Keel.GPIO.RP2350.Claim (LED, (others => <>), Stat);
   Open (Bus, SDA => 4, SCL => 5, Rate => 400_000, Result => Stat);
   BME.Initialize (Sensor, Bus, RStat);
   Keel.Trace.Put_Line ("BME280: " & RStat'Image);

   loop
      BME.Start (Sensor, Bus, RStat);
      Keel.Time.Bare.Wait_Until
        (Keel.Time.Bare.Clock + Microseconds (Measure_Time));
      BME.Collect (Sensor, Bus, R, RStat);
      if RStat = Ok then
         Keel.GPIO.RP2350.Set (LED, (if R.Centi_C > Warm then High else Low));
         Keel.Trace.Put_Line ("temperature" & R.Centi_C'Image & " cC");
      end if;
      Keel.Time.Bare.Wait_Until (Keel.Time.Bare.Clock + Milliseconds (1_000));
   end loop;
end My_App;
```

## 5. Build and flash

```sh
alr build
picotool uf2 convert bin/my_app -t elf bin/my_app.uf2
```

Copy `bin/my_app.uf2` to the board in BOOTSEL mode, or use any of the
ways in [Getting started](../getting-started.md#4-flash-a-pico-2-w).
`../keel/tools/flash uf2 .` also works: it converts the crate's first
executable.

!!! success "Verified"
    These three files were built exactly as shown, in a crate outside
    the repository with Keel 0.7.0 next to it.

## Keeping up with Keel

Keel is pre-1.0, so an update can change an API. Your crate builds
against whatever the `keel/` clone has checked out:

- Stay on a tag (`git checkout v0.7.0`) until you choose to move.
- To move, check out the new tag, rebuild, and read the
  [release notes](https://github.com/tradevolta/keel/releases) for
  changes.

## Growing the application

- More devices: instantiate more drivers on the same bus; each needs
  only its address. See [Drivers](../drivers/index.md).
- More files: add packages under `src/`. Put your pins and peripherals
  in one package (say `Board`) so each has one owner.
- Interrupts: put handlers in a library-level package; see
  [Interrupts and timers](../hal/interrupts.md).
- Tests on your PC: write the logic as generics and test them with the
  fakes; see [Testing on the host](../libraries/testing.md).
- A full logger: [A sensor logger](sensor-logger.md).
