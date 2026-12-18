--  SPDX-License-Identifier: Apache-2.0
with Keel.Telephony.Fake_Transport;
with Keel.Telephony.SIM7600;
package Keel.Telephony.Test_Modem is new Keel.Telephony.SIM7600
  (Write => Keel.Telephony.Fake_Transport.Write,
   Read => Keel.Telephony.Fake_Transport.Read,
   Is_Open => Keel.Telephony.Fake_Transport.Is_Open);
