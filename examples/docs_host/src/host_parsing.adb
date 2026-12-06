--  SPDX-License-Identifier: Apache-2.0
--  Text from devices: check and split an NMEA sentence from a GPS,
--  queue bytes in a ring buffer the way a UART driver does, and sort
--  the lines a Wi-Fi modem sends back to AT commands.
with Ada.Text_IO;     use Ada.Text_IO;
with Keel.AT_Replies; use Keel.AT_Replies;
with Keel.NMEA;       use Keel.NMEA;
with Keel.Ring_Buffers;

procedure Host_Parsing is
   package Bytes is new Keel.Ring_Buffers
     (Element => Character, Initial => ' ', Size_Bits => 6);   --  64 slots

   GGA : constant String :=
     "$GPGGA,123519,4807.038,N,01131.000,E,1,08,0.9,545.4,M,46.9,M,,*47";
   First, Last : Natural;
   Found       : Boolean;
   Ring        : Bytes.Ring;
   C           : Character;
   Text        : String (1 .. Bytes.Capacity);
   N           : Natural := 0;
begin
   --  NMEA: the checksum, then field 2, the latitude
   Put_Line ("GGA: " & Check (GGA)'Image);
   Put_Line ("bad: " & Check (GGA (GGA'First .. GGA'Last - 1) & "8")'Image);
   Keel.NMEA.Field (GGA, 2, First, Last, Found);
   if Found then
      Put_Line ("latitude field: " & GGA (First .. Last));
   end if;

   --  A ring: an interrupt handler pushes, the main loop pops
   for Ch of String'("hello") loop
      if not Bytes.Is_Full (Ring) then
         Bytes.Push (Ring, Ch);
      end if;
   end loop;
   while not Bytes.Is_Empty (Ring) loop
      Bytes.Pop (Ring, C);
      N := N + 1;
      Text (N) := C;
   end loop;
   Put_Line ("ring gave: " & Text (1 .. N));

   --  AT replies while +CWJAP (join a network) is in progress
   Put_Line ("""OK"" is " & Classify ("OK", "+CWJAP")'Image);
   Put_Line ("""+CWJAP:1"" is " & Classify ("+CWJAP:1", "+CWJAP")'Image);
   Put_Line ("""WIFI GOT IP"" is " & Classify ("WIFI GOT IP", "+CWJAP")'Image);
   declare
      Code  : Natural;
      Valid : Boolean;
   begin
      Error_Number ("+CME ERROR: 30", Code, Valid);
      Put_Line ("+CME ERROR: 30 is error" & Code'Image);
   end;
end Host_Parsing;
