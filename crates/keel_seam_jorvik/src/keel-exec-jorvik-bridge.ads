--  SPDX-License-Identifier: Apache-2.0
--  A handler that already exists, called by the runtime. On a board
--  with the light-tasking runtime the runtime owns the vector table,
--  and a handler is a protected procedure with Attach_Handler. A
--  Keel driver exports its handler as a plain procedure, for the
--  table of Keel's own startup. This calls it from the runtime's:
--  the driver doesn't change. Ceiling must be at least the priority
--  the driver gives the interrupt, as the runtime numbers them.
with Ada.Interrupts;
with System;

generic
   ID      : Ada.Interrupts.Interrupt_ID;
   Ceiling : System.Interrupt_Priority;
   with procedure Handler;
package Keel.Exec.Jorvik.Bridge is
   protected Object with Interrupt_Priority => Ceiling is
      procedure Fire
        with Attach_Handler => ID;
   end Object;
end Keel.Exec.Jorvik.Bridge;
