# Control and filters

Two small packages in `keel_core`, in integers, proved free of overflow,
that run the same on a board and on your PC.

## `Keel.Filter`

- `Median3 (A, B, C)`: the middle of three readings. Throws away a
  single wild reading.
- `Smoother`: an exponential average that keeps 8 extra bits, so it has
  no dead band (a plain integer average stops moving when the reading is
  close). `Start (V)`, `Update (F, X, Shift)`, `Value (F)`; a bigger
  `Shift` (1 .. 8) smooths more and follows more slowly.

## `Keel.Control.PID`

A fixed-point PID controller, run once a period:

- Gains are whole numbers of 1/4096 (`Unity`): Kp = 1.5 is `6_144`.
- The output is clamped to `-Max .. Max`, which you can change every
  step, and so is the integral, which also stops growing while the
  output is at the bound (anti-windup).
- The derivative acts on the measurement, not the error, so a step of
  the setpoint doesn't kick the output.

| Call | What it does |
|---|---|
| `Start (Measured)` | A controller with no history |
| `Step (C, Gains, Set, Now, Max, Output)` | One period: setpoint, measurement, bound; the output |
| `Integral`, `Last_Measured` | Inspect its state |

Reference: [Keel.Filter](../reference/keel_core/keel-filter.md),
[Keel.Control](../reference/keel_core/keel-control.md),
[Keel.Control.PID](../reference/keel_core/keel-control-pid.md).

## Example: on your PC

A noisy signal cleaned up, then a simulated heater held at 50 degrees.
Run it with `./bin/host_filter_pid` in `examples/docs_host`.

```ada title="examples/docs_host/src/host_filter_pid.adb"
--8<-- "examples/docs_host/src/host_filter_pid.adb"
```

## Example: motor speed control on the Pico 2 W

See the [TB6612FNG page](../drivers/tb6612.md#example): a PID at
100 Hz, an encoder for the speed, and an H-bridge driving the motor.
