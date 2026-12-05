--  SPDX-License-Identifier: Apache-2.0
with Keel.Interrupts;

package body Bridges is
   DMA_IRQ_0 : constant Keel.Interrupts.IRQ := 10;

   procedure Prepare is
   begin
      Keel.Interrupts.Disable (DMA_IRQ_0);
   end Prepare;
end Bridges;
