--  SPDX-License-Identifier: Apache-2.0
--  Keel.Net (experimental) on the host: the fake backend, TCP and UDP
--  sockets with caller-owned buffers, the TCP stream, and the
--  protocol libraries above them.
with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line;
with Checks;
with Socket_Tests;
with Cbor_Tests;
with Dns_Tests;
with Mqtt_Tests;
with Mqtt5_Tests;
with Http_Tests;
with Phase3_Tests;

procedure Net_Host is
begin
   Socket_Tests.Run;
   Cbor_Tests.Run;
   Dns_Tests.Run;
   Mqtt_Tests.Run;
   Mqtt5_Tests.Run;
   Http_Tests.Run;
   Phase3_Tests.Run;
   Put_Line (Natural'Image (Checks.Passed) & " passed,"
             & Natural'Image (Checks.Failures) & " failed");
   if Checks.Failures > 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Net_Host;
