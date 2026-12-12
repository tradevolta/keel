--  A word the program updates as it goes, saved with a crash dump:
--  which step it was in when it faulted
Breadcrumb : Interfaces.Unsigned_32 := 0 with Volatile;

--  Called by the HardFault handler with what it found, before its
--  report, to keep a crash dump. It runs in the fault handler: it
--  must not wait for an interrupt. Null: no hook.
type Fault_Hook is access procedure (D : Keel.Crash.Dump);
On_Fault : Fault_Hook := null with Volatile;
