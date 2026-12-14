--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.One_Wire_Bus.Bus_Adapter
  with SPARK_Mode => Off
is
   use type Keel.OneWire.Status;

   procedure Open (H : in out Host; Stat : out Keel.Device.Status) is
   begin
      if H.Opened then
         Stat := In_Use;
         return;
      end if;
      H.Opened := True;
      H.Last_Bus := Keel.OneWire.Ok;
      Stat := Ok;
   end Open;

   procedure Close (H : in out Host) is
   begin
      H.Opened := False;
   end Close;

   overriding procedure Reset
     (H : in out Host; Present : out Boolean;
      Stat : out Keel.Device.Status)
   is
      W : Keel.OneWire.Status;
   begin
      Present := False;
      if not H.Opened then
         Stat := Not_Open;
         return;
      end if;
      Wire.Reset (H.Port.all, Present, W);
      H.Last_Bus := W;
      Stat := (if W = Keel.OneWire.Ok then Ok else Io_Error);
   end Reset;

   overriding procedure Touch_Bit
     (H : in out Host; Bit : Boolean; Got : out Boolean;
      Stat : out Keel.Device.Status)
   is
      W : Keel.OneWire.Status;
   begin
      Got := False;
      if not H.Opened then
         Stat := Not_Open;
         return;
      end if;
      Wire.Touch (H.Port.all, Bit, Got, W);
      H.Last_Bus := W;
      Stat := (if W = Keel.OneWire.Ok then Ok else Io_Error);
   end Touch_Bit;
end Keel.Device.One_Wire_Bus.Bus_Adapter;
