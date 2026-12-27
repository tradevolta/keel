--  SPDX-License-Identifier: Apache-2.0
with Interfaces;
with Checks;
with Keel.Net; use Keel.Net;
with Keel.Net.CoAP;
with Keel.OTA;
with Keel.Net.Provisioning;
with Keel.Time;

package body Phase3_Tests is
   use type Keel.Net.CoAP.Parse_Status;
   use type Keel.Net.CoAP.Client_State;
   use type Keel.OTA.Slot_Id;
   use type Keel.OTA.Slot_State;
   use type Keel.Net.Provisioning.Prov_State;
   use type Interfaces.Unsigned_16;
   use type Keel.Time.Time;

   procedure Run is
      C : Keel.Net.CoAP.Client (Rx_Size => 128, Tx_Size => 128);
      St : Net_Status;
      Token : Byte_Array (0 .. 1) := [16#AB#, 16#CD#];
      Retr : Boolean;
      T : Keel.Net.CoAP.Msg_Type;
      TKL, Code : Natural;
      Id : Interfaces.Unsigned_16;
      PS : Keel.Net.CoAP.Parse_Status;
      O : Keel.OTA.Checker;
      M : Keel.Net.Provisioning.Machine;
      SSID : Byte_Array (0 .. 3) := [16#6B#, 16#65#, 16#65#, 16#6C#];
      Key : Byte_Array (0 .. 7) := [others => 16#31#];
   begin
      Keel.Net.CoAP.Start (C, 0, St);
      Checks.Check ("coap: start", St = Ok);
      Keel.Net.CoAP.Request
        (C, 0, 1, 16#1234#, Token, "t", [0 => 0], 0, St);
      Checks.Check ("coap: GET queued",
                    St = Ok and then Keel.Net.CoAP.Tx_Length (C) > 4);
      Keel.Net.CoAP.Parse_Header
        (Keel.Net.CoAP.Tx_Data (C), T, TKL, Code, Id, PS);
      Checks.Check ("coap: header",
                    PS = Keel.Net.CoAP.Ok
                    and then TKL = 2 and then Id = 16#1234#);
      --  ACK 2.05 Content, same id, empty payload
      declare
         Ack : Byte_Array (0 .. 5) :=
           [16#62#, 16#45#, 16#12#, 16#34#, 16#AB#, 16#CD#];
      begin
         Keel.Net.CoAP.On_Datagram (C, Ack, 0, St);
         Checks.Check ("coap: ack completes",
                       St = Ok
                       and then Keel.Net.CoAP.State_Of (C) =
                         Keel.Net.CoAP.Complete
                       and then Keel.Net.CoAP.Code_Of (C) = 16#45#);
      end;
      Keel.Net.CoAP.Start (C, 0, St);
      Keel.Net.CoAP.Request
        (C, 0, 1, 1, Token, "x", [1 .. 0 => 0], 0, St);
      Keel.Net.CoAP.Tick (C, Keel.Time.Time (2_000_000), Retr);
      Checks.Check ("coap: retransmit after ACK timeout", Retr);
      for I in 1 .. 4 loop
         Keel.Net.CoAP.Tick
           (C, Keel.Time.Time (2_000_000 * (I + 1)), Retr);
      end loop;
      Checks.Check ("coap: retries bounded",
                    Keel.Net.CoAP.State_Of (C) = Keel.Net.CoAP.Failed);

      Checks.Check ("ota: newer version",
                    Keel.OTA.Newer ((1, 2, 0), (1, 1, 9)));
      Keel.OTA.Start (O, Keel.OTA.Slot_A, (1, 0, 0));
      Keel.OTA.Mark_Written
        (O, Keel.OTA.Slot_B,
         (Ver => (0, 9, 0), Size => 100, Signed => True));
      Keel.OTA.Check_Image (O, Keel.OTA.Slot_B, True, False, St);
      Checks.Check ("ota: downgrade rejected",
                    St = Security_Error
                    and then not Keel.OTA.Bootable (O, Keel.OTA.Slot_B));
      Keel.OTA.Mark_Written
        (O, Keel.OTA.Slot_B,
         (Ver => (1, 1, 0), Size => 100, Signed => True));
      Keel.OTA.Check_Image (O, Keel.OTA.Slot_B, False, False, St);
      Checks.Check ("ota: bad signature rejected", St = Security_Error);
      Keel.OTA.Mark_Written
        (O, Keel.OTA.Slot_B,
         (Ver => (1, 1, 0), Size => 100, Signed => True));
      Keel.OTA.Check_Image (O, Keel.OTA.Slot_B, True, False, St);
      Checks.Check ("ota: good image verified",
                    St = Ok and then Keel.OTA.Bootable (O, Keel.OTA.Slot_B));
      Keel.OTA.Confirm (O, Keel.OTA.Slot_B, St);
      Checks.Check ("ota: confirm switches slot",
                    St = Ok
                    and then Keel.OTA.Active_Of (O) = Keel.OTA.Slot_B);
      --  Unconfirmed candidate: roll back
      Keel.OTA.Start (O, Keel.OTA.Slot_A, (1, 0, 0));
      Keel.OTA.Mark_Written
        (O, Keel.OTA.Slot_B,
         (Ver => (1, 1, 0), Size => 100, Signed => True));
      Keel.OTA.Check_Image (O, Keel.OTA.Slot_B, True, False, St);
      --  Active stays A until Confirm; Rollback is a no-op here
      Keel.OTA.Rollback (O);
      Checks.Check ("ota: rollback keeps confirmed slot",
                    Keel.OTA.Active_Of (O) = Keel.OTA.Slot_A
                    and then Keel.OTA.State_Of (O, Keel.OTA.Slot_A) =
                      Keel.OTA.Confirmed);

      Keel.Net.Provisioning.Reset (M);
      Keel.Net.Provisioning.Set_Credentials (M, SSID, Key, St);
      Checks.Check ("prov: credentials set",
                    St = Ok
                    and then Keel.Net.Provisioning.State_Of (M) =
                      Keel.Net.Provisioning.Credentials_Set);
      Keel.Net.Provisioning.Set_Credentials (M, SSID, [0 => 1], St);
      Checks.Check ("prov: short key rejected", St = Invalid_Config);
      Keel.Net.Provisioning.Start_Connect (M, St);
      Keel.Net.Provisioning.On_Connected (M);
      Checks.Check ("prov: connected",
                    Keel.Net.Provisioning.State_Of (M) =
                      Keel.Net.Provisioning.Connected);
   end Run;
end Phase3_Tests;
