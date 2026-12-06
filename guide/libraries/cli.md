# Command shell (keel_cli)

**What it does.** A command shell over any console: register commands,
call `Start` once, then `Poll` from your main loop. `Poll` never waits.
It echoes what you type, handles Backspace, CR/LF/CR LF and Ctrl-C
(`Keel.CLI.Lines`), splits the line into words and numbers
(`Keel.CLI.Words`), and runs the command. `help` is built in. Lines and
Words are proved free of run-time errors.

The console is anything with `Keel.Bus.UART.Text_Signature`: a UART
(`Keel.Bus.UART.RP2350.Console (UART0).Fits`, or the STM32G4's LPUART1)
or the USB serial port.

## Main calls

| Call | Package | What it does |
|---|---|---|
| `package Shell is new Keel.CLI.Shell (Console, Prompt => "keel> ")` | | A shell on a console |
| `Shell.Register (Name, Usage, Handler'Access, Stat)` | `Keel.CLI.Shell` | Add a command |
| `Shell.Start (Banner)`, `Shell.Poll` | `Keel.CLI.Shell` | Start; run what has arrived |
| `Shell.Put_Line`, `Shell.Show_Usage` | `Keel.CLI.Shell` | Answer from a handler |
| `Count (Args)`, `Word (Args, N)`, `To_Number` | `Keel.CLI.Words` | Read the arguments: word 1 is the command |

!!! warning "Handlers are library-level"
    The shell keeps handlers as access values, so a handler must be a
    library-level procedure (in a package), not one nested in your main
    program. On the light runtime a nested one fails to compile with
    `violation of restriction "No_Implicit_Dynamic_Code"`. The example
    keeps the shell and its commands in a package, `Console_IO`.

Reference: [Keel.CLI.Shell](../reference/keel_cli/keel-cli-shell.md),
[Keel.CLI.Words](../reference/keel_cli/keel-cli-words.md),
[Keel.CLI.Lines](../reference/keel_cli/keel-cli-lines.md).

## Example: a shell with two commands (Pico 2 W)

Open the Debug Probe's serial port at 115 200 baud and type `help`.

```ada title="examples/docs_pico2w/src/console_io.ads"
--8<-- "examples/docs_pico2w/src/console_io.ads"
```

```ada title="examples/docs_pico2w/src/console_io.adb"
--8<-- "examples/docs_pico2w/src/console_io.adb"
```

```ada title="examples/docs_pico2w/src/cli_shell.adb"
--8<-- "examples/docs_pico2w/src/cli_shell.adb"
```

On the NUCLEO, see the book's `book/ch15_keelsh_nucleo` project.
