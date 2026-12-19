--  SPDX-License-Identifier: Apache-2.0
--  Library-level host entropy and wall-clock callbacks for tls_interop.
with Interfaces;
with Keel.Net;

package Host_Platform is
   procedure Host_Entropy
     (Data : out Keel.Net.Byte_Array; Stat : out Keel.Net.Net_Status);

   function Host_Clock return Interfaces.Integer_64;
   function Future_Clock return Interfaces.Integer_64;
   function Past_Clock return Interfaces.Integer_64;
end Host_Platform;
