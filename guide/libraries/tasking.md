# Tasking (keel_seam_jorvik)

**What it does.** Runs Keel's [seam](../concepts/seams.md) on Ada tasks
under the Jorvik profile, with a light-tasking runtime:

- `Keel.Time.Jorvik`: `Clock` and `Wait_Until` on `Ada.Real_Time`.
- `Keel.Sync.Jorvik.Event`: a protected object; `Wait` blocks the task
  in an entry while others run. `Signal` from a task or a handler.
- `Keel.Exec.Jorvik.Periodic`: a job run once a period by a task you
  declare, with a phase, and statistics (releases, overruns, longest run,
  release lateness). `Keel.Exec.Schedule` keeps the period from drifting.
- `Keel.Sync.Jorvik.Double_Buffer`: the writer task claims the back
  element, fills it in place and publishes; the reader acquires the
  newest. Neither ever waits; a sample that can't be taken is counted.
- `Keel.Exec.Jorvik.Bridge`: calls an existing Keel interrupt handler
  from the runtime's vector table.
- In `keel_core`: `Keel.Exec.Load` (a task's CPU share) and
  `Keel.Exec.Stack` (stack painting and measuring).

## Boards and limits

| | Pico 2 W | NUCLEO-G474RE |
|---|---|---|
| Runtime | `light_tasking_rp2350`, two cores | `light_tasking_stm32g4xx`, one core |
| Chip HAL | not as a crate: compile the RP2350 HAL's sources in (see `book/v2_ch05_pipeline`); set `Time_Base_Timer = "TIMER1"` so TIMER0 stays Keel's | none: the runtime keeps SysTick; I2C doesn't work with tasking |
| Example here | | `examples/docs_jorvik` |

The project needs `pragma Profile (Jorvik);` in a configuration file
(`gnat.adc`) and the runtime's `ravenscar_build.gpr`. The example's
`alire.toml`, `docs_jorvik.gpr` and `gnat.adc` show the set-up.

## Main calls

| Call | What it does |
|---|---|
| `package P is new Keel.Exec.Jorvik.Periodic (Period => 100_000, Job => My_Job)` | A periodic job, at library level |
| `task T with Priority => 20, Storage_Size => 2_048;` and `P.Run` in its body | The task that runs it |
| `P.Start`, `P.Statistics` | Release it; its timing |
| `Keel.Sync.Jorvik.Signal (E)`, `Wait (E)` | Events between tasks |
| `package B is new Keel.Sync.Jorvik.Double_Buffer (Sample)`; `Claim`, `Publish`, `Acquire`, `Release` | Hand samples over |

Reference: [Keel.Exec.Jorvik](../reference/keel_seam_jorvik/keel-exec-jorvik.md),
[Keel.Exec.Jorvik.Periodic](../reference/keel_seam_jorvik/keel-exec-jorvik-periodic.md),
[Keel.Sync.Jorvik](../reference/keel_seam_jorvik/keel-sync-jorvik.md),
[Keel.Sync.Jorvik.Double_Buffer](../reference/keel_seam_jorvik/keel-sync-jorvik-double_buffer.md),
[Keel.Time.Jorvik](../reference/keel_seam_jorvik/keel-time-jorvik.md).

## Example: two tasks on the NUCLEO-G474RE

```ada title="examples/docs_jorvik/src/demo_tasks.ads"
--8<-- "examples/docs_jorvik/src/demo_tasks.ads"
```

```ada title="examples/docs_jorvik/src/demo_tasks.adb"
--8<-- "examples/docs_jorvik/src/demo_tasks.adb"
```

```ada title="examples/docs_jorvik/src/tasks_demo.adb"
--8<-- "examples/docs_jorvik/src/tasks_demo.adb"
```

```toml title="examples/docs_jorvik/alire.toml"
--8<-- "examples/docs_jorvik/alire.toml"
```

For two cores on the Pico 2 W, with sensors and a display, see the
book's `book/v2_ch05_pipeline` (Volume 2, Chapter 5).
