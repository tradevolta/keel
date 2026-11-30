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
