# Concepts

A few ideas run through all of Keel. Read these pages once and every
component page will make sense.

- [Crates and layers](crates.md): which crate holds what, and how a
  program, a driver and a chip HAL fit together.
- [The seams](seams.md): time and events, on bare metal or on Ada
  tasks.
- [Boards and project setup](boards.md): the `alire.toml` and project
  file of a Keel program, startup, linking and the clock.
- [Errors, contracts and SPARK](errors.md): status results instead of
  exceptions, ownership of pins and peripherals, and what is proved.
- [Units and time](units.md): `"1 kHz"`, `"20 ms"`, `Time` and
  `Time_Span`.
