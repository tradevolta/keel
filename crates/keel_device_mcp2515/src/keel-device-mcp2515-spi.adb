--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.MCP2515.SPI
  with SPARK_Mode => Off
is
   use type CAN.Status;

   procedure Open
     (C : in out Controller;
      Crystal : CAN.Clock_Hz;
      Bit_Rate : CAN.Bit_Rate;
      Stat : out Status;
      Run : CAN.Mode := CAN.Normal)
   is
      K : Keel.Status;
      H : Keel.Device.Status;
   begin
      if not C.Device.Is_Open then
         Stat := Not_Open;
         return;
      end if;
      C.Device.Acquire (H);
      if H = Ok then
         C.Device.Release (H);
      else
         Stat := H;
         return;
      end if;
      Driver.Start (C.Chip, C.Device.all, Crystal, Bit_Rate, Run, K);
      Stat := (case K is
                 when Keel.Ok => Ok,
                 when Keel.In_Use => In_Use,
                 when Keel.Not_Supported => Not_Supported,
                 when Keel.Timeout => Io_Error);
   end Open;

   function Is_Open (C : Controller) return Boolean is
     (Driver.Started (C.Chip));

   procedure Send
     (C : in out Controller; F : CAN.Frame; Stat : out Status)
   is
      K : CAN.Status;
   begin
      if not Is_Open (C) then
         Stat := Not_Open;
         return;
      end if;
      Driver.Send (C.Chip, C.Device.all, F, K);
      Stat := (case K is
                 when CAN.Ok => Ok,
                 when CAN.Full => In_Use,
                 when others => Io_Error);
   end Send;

   procedure Receive
     (C : in out Controller; F : out CAN.Frame; Got : out Boolean;
      Stat : out Status) is
   begin
      Got := False;
      if not Is_Open (C) then
         F := (others => <>);
         Stat := Not_Open;
         return;
      end if;
      Driver.Receive (C.Chip, C.Device.all, F, Got);
      Stat := Ok;
   end Receive;

   procedure Check_Health
     (C : in out Controller; H : out CAN.Health; Stat : out Status) is
   begin
      if not Is_Open (C) then
         H := (others => <>);
         Stat := Not_Open;
         return;
      end if;
      Driver.Check (C.Chip, C.Device.all, H);
      Stat := Ok;
   end Check_Health;

   function Overruns_Of (C : Controller) return Natural is
     (Driver.Overruns (C.Chip));
   function Sent_Of (C : Controller) return Natural is
     (Driver.Sent (C.Chip));
   function Received_Of (C : Controller) return Natural is
     (Driver.Received (C.Chip));
end Keel.Device.MCP2515.SPI;
