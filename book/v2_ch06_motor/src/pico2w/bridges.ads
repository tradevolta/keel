--  SPDX-License-Identifier: Apache-2.0
--  The chip HAL's interrupt handlers, handed to the runtime, as in
--  Chapter 5: the console's UART, the sensor bus and Keel's own
--  alarm, all on CPU 1 (core 0). Core 1 takes no interrupt but the
--  runtime's own, which wakes the control task.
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
   procedure Alarm_Handler
     with Import, Convention => C, External_Name => "keel_isr_3";

   package UART0 is new Keel.Exec.Jorvik.Bridge
     (Ada.Interrupts.Names.UART0_Interrupt_CPU_1, 242, UART0_Handler);
   package I2C0 is new Keel.Exec.Jorvik.Bridge
     (Ada.Interrupts.Names.I2C0_Interrupt_CPU_1, 242, I2C0_Handler);
   package Alarm is new Keel.Exec.Jorvik.Bridge
     (Ada.Interrupts.Names.TIMER0_IRQ_3_Interrupt_CPU_1, 241,
      Alarm_Handler);
end Bridges;
