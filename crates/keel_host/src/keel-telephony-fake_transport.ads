--  SPDX-License-Identifier: Apache-2.0
--  Keel.Telephony.Fake_Transport: a scripted UART for host tests.
--  Peer_Send supplies modem replies; Peer_Take takes commands sent by
--  the driver. Chunk limits exercise partial reads and writes. This is
--  a singleton transport, matching the callback-only engine signature;
--  it is not tasking-safe and is not for embedded use.
package Keel.Telephony.Fake_Transport is
   Capacity : constant := 4_096;

   procedure Open;
   procedure Close;
   procedure Reset;
   function Is_Open return Boolean;

   procedure Write
     (Text : String; Sent : out Natural; Stat : out Keel.Telephony.Status);
   procedure Read
     (Text : out String; Last : out Natural;
      Stat : out Keel.Telephony.Status);

   procedure Peer_Send (Text : String);
   procedure Peer_Take (Text : out String; Last : out Natural);
   function Peer_Pending_Of return Natural;
   function Device_Pending_Of return Natural;
   function Dropped_Of return Natural;

   procedure Set_Read_Chunk (Chunk : Positive);
   procedure Set_Write_Chunk (Chunk : Positive);
   procedure Set_Read_Status (Stat : Keel.Telephony.Status);
   procedure Set_Write_Status (Stat : Keel.Telephony.Status);
end Keel.Telephony.Fake_Transport;
