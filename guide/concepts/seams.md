# The seams

Keel's drivers need two things from whatever runs them: **a clock** to
wait on, and **events** that an interrupt handler signals and the
program waits for. Keel calls these the *seam* between the HAL and the
layer that runs it. A driver is written against the seam's signatures,
so it runs unchanged on either backend.

| | Bare metal | Ada tasks (Jorvik) |
|---|---|---|
| Clock | `Keel.Time.Bare` | `Keel.Time.Jorvik` |
| Events | `Keel.Sync.Bare` | `Keel.Sync.Jorvik` |
| Periodic jobs | your own loop | `Keel.Exec.Jorvik.Periodic` |
| Runtime | `light_rp2350`, `light_stm32g4xx` | `light_tasking_rp2350`, `light_tasking_stm32g4xx` |
| Crate | in `keel_rp2350` / `keel_stm32g4` | `keel_seam_jorvik` |

## Bare metal: `Keel.Time.Bare` and `Keel.Sync.Bare`

This is what most examples use. There is one thread of control, your
main program, plus interrupt handlers.

- `Keel.Time.Bare.Clock` returns a `Keel.Time.Time`, microseconds since
  `Start`. On the RP2350 it is TIMER0's 64-bit counter; on the STM32G474
  it is SysTick, counted by Keel's handler (so it needs
  `Startup = "keel"`).
- `Keel.Time.Bare.Wait_Until (Deadline)` sleeps the core with WFI until
  the deadline.
- A `Keel.Sync.Bare.Event` is an atomic flag. A handler calls `Signal`,
  the program calls `Wait`, which sleeps with WFI between looks. There
  is also a `Wait` with a deadline that returns `Timeout`.
- `Enter_Critical` / `Leave_Critical` mask interrupts, and nest.

```ada
--  Once, at the start (after any clock change on the STM32G4):
Keel.Time.Bare.Start (Keel.Clock.RP2350.Crystal);       --  RP2350
Keel.Time.Bare.Start (Keel.Clock.STM32G4.Sys_Frequency); --  STM32G4
```

The [time page](../hal/time.md) and the
[interrupts page](../hal/interrupts.md) show both in complete programs.

## Ada tasks: `keel_seam_jorvik`

With a light-tasking runtime you can write Ada tasks, protected objects
and `delay until`, under the Jorvik profile (`pragma Profile (Jorvik)`).
`keel_seam_jorvik` gives the same seam on top of them:

- `Keel.Time.Jorvik.Clock` and `Wait_Until`, on `Ada.Real_Time`.
- `Keel.Sync.Jorvik.Event`: a protected object; `Wait` blocks the task
  in a protected entry, so other tasks run.
- `Keel.Exec.Jorvik.Periodic`: a job run once a period by a task you
  declare, with release, overrun and timing statistics.
- `Keel.Sync.Jorvik.Double_Buffer`: hand the newest sample from one
  task to another without either waiting.
- `Keel.Exec.Jorvik.Bridge`: call an existing Keel interrupt handler
  from the runtime's vector table.

See [Tasking](../libraries/tasking.md) for a complete example.

!!! warning "Tasking and the chip HALs"
    The tasking runtimes bring their own startup and vector table, and
    the tasking runtime for the STM32G4 keeps SysTick for itself. The
    `keel_rp2350` and `keel_stm32g4` crates name the *light* runtime as
    theirs, so a tasking program doesn't depend on them as crates. The
    book's Volume 2 Chapter 5 and 6 projects for the Pico compile the
    RP2350 HAL's sources into the program instead (see
    `book/v2_ch05_pipeline/`), and the NUCLEO ones use no chip HAL at all.
    Treat tasking plus chip HAL as advanced, and start from those
    projects if you need it. On the NUCLEO, I2C doesn't work with
    tasking.

## Writing your own code against the seam

If a package of yours needs to wait, take the clock as a generic
parameter instead of calling `Keel.Time.Bare` directly:

```ada
with Keel.Time;
generic
   with package Clock is new Keel.Time.Clock_Signature (<>);
package My_Sensor_Poller is
   ...
end My_Sensor_Poller;
```

Instantiate it with `Keel.Time.Bare.Clock` and `Wait_Until` on bare
metal, or the Jorvik ones in a tasking program, or a fake clock in a
host test.
