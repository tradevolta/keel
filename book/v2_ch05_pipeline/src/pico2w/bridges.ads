--  SPDX-License-Identifier: Apache-2.0
--  The chip HAL's interrupt handlers, handed to the runtime. Each
--  is an exported procedure in a Keel package; a bridge is a
--  protected handler that calls it. Keel's priorities and the
--  runtime's agree: 4 is level 64, the runtime's 242, and 8 is
--  level 128, its 241.
with Ada.Interrupts.Names;
with Keel.Exec.Jorvik.Bridge;

package Bridges is
   --  Core 0's controller no longer takes the DMA's interrupt,
   --  which Chapter 16's board enabled there
   procedure Prepare;

   procedure UART0_Handler
     with Import, Convention => C, External_Name => "keel_isr_33";
   procedure I2C0_Handler
     with Import, Convention => C, External_Name => "keel_isr_36";
   procedure DMA_Handler
     with Import, Convention => C, External_Name => "keel_isr_10";
   procedure Alarm_Handler
     with Import, Convention => C, External_Name => "keel_isr_3";

   --  The runtime counts its CPUs from 1: CPU 1 is core 0, where
   --  the console, the sampler and the bus are, and where the
   --  clock's alarm rings ...
   package UART0 is new Keel.Exec.Jorvik.Bridge
     (Ada.Interrupts.Names.UART0_Interrupt_CPU_1, 242, UART0_Handler);
   package I2C0 is new Keel.Exec.Jorvik.Bridge
     (Ada.Interrupts.Names.I2C0_Interrupt_CPU_1, 242, I2C0_Handler);
   package Alarm is new Keel.Exec.Jorvik.Bridge
     (Ada.Interrupts.Names.TIMER0_IRQ_3_Interrupt_CPU_1, 241,
      Alarm_Handler);

   --  ... and CPU 2 is core 1, where the filter draws and the
   --  display's DMA finishes. Only there: the DMA's interrupt goes
   --  to both cores' controllers, and a handler that ran on both
   --  would count each transfer twice.
   package DMA is new Keel.Exec.Jorvik.Bridge
     (Ada.Interrupts.Names.DMA_IRQ_0_Interrupt_CPU_2, 241, DMA_Handler);
end Bridges;
