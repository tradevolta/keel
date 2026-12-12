procedure Report (Frame : System.Address) is
   Stacked : constant Stacked_Frame
     with Import, Address => Frame;
begin
   Keel.Startup.Last_Fault :=
     (CFSR => SCB.CFSR, HFSR => SCB.HFSR,
      MMFAR => SCB.MMFAR, BFAR => SCB.BFAR);
   if Keel.Startup.On_Fault /= null then
      Keel.Startup.On_Fault
        ((PC => Stacked.PC, LR => Stacked.LR, xPSR => Stacked.xPSR,
          Frame =>
            Keel.Crash.Word
              (System.Storage_Elements.To_Integer (Frame)),
          CFSR => SCB.CFSR, HFSR => SCB.HFSR, MMFAR => SCB.MMFAR,
          BFAR => SCB.BFAR,
          Breadcrumb => Keel.Startup.Breadcrumb));
   end if;
   if Keel.Trace.Ready then
      Print (SCB.CFSR, SCB.HFSR, SCB.MMFAR, SCB.BFAR, Stacked);
   end if;
   loop
      WFI;
   end loop;
end Report;
