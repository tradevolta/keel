--  SPDX-License-Identifier: Apache-2.0
--  USB_Port on the host: the model controller
with Test_Bench; use Test_Bench;
with USB_Model;

package body USB_Port is
   pragma Warnings (Off, "formal parameter ""C"" is not referenced");

   procedure Open (Stat : out Status) is
   begin
      Stat := (if Refuse_Open then Not_Supported else Ok);
   end Open;

   function Name return String is ("model controller, host test");

   procedure Poll (C : in out Controller; E : out Event) is
   begin
      USB_Model.Poll (Model, E);
   end Poll;

   procedure Open_Endpoint
     (C : in out Controller; E : Endpoint; Kind : Transfer_Type;
      Size : Packet_Length) is
   begin
      USB_Model.Open (Model, E, Kind, Size);
   end Open_Endpoint;

   procedure Send
     (C : in out Controller; N : Endpoint_Number; Data : Byte_Array) is
   begin
      USB_Model.Send (Model, N, Data);
   end Send;

   procedure Arm (C : in out Controller; N : Endpoint_Number) is
   begin
      USB_Model.Arm (Model, N);
   end Arm;

   procedure Take
     (C : in out Controller; N : Endpoint_Number;
      Data : out Byte_Array; Count : out Packet_Length) is
   begin
      USB_Model.Take (Model, N, Data, Count);
   end Take;

   procedure Stall
     (C : in out Controller; E : Endpoint; On : Boolean) is
   begin
      USB_Model.Stall (Model, E, On);
   end Stall;

   procedure Set_Address (C : in out Controller; A : Device_Address) is
   begin
      USB_Model.Set_Address (Model, A);
   end Set_Address;

   procedure Connect (C : in out Controller; On : Boolean) is
   begin
      USB_Model.Connect (Model, On);
   end Connect;

   --  The model has no frames, no bus errors and no wires: the bus
   --  idles in J
   function Frame return Natural is (0);
   function Errors return Natural is (0);
   function Line_State return Natural is (1);
end USB_Port;
