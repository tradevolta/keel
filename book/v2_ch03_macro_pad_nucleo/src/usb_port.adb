--  SPDX-License-Identifier: Apache-2.0
--  USB_Port on the NUCLEO-G474RE: the USB peripheral on PA11 and
--  PA12, its clock HSI48, which Open starts.
with Keel.USB.STM32G4;

package body USB_Port is
   package UDC renames Keel.USB.STM32G4;

   Chip : UDC.Controller;

   procedure Open (Stat : out Status) is
   begin
      UDC.Open (Chip, Stat);
   end Open;

   function Name return String is
     ("USB, full speed, PA11/PA12 on CN10");

   pragma Warnings (Off, "formal parameter ""C"" is not referenced");

   procedure Poll (C : in out Controller; E : out Event) is
   begin
      UDC.Poll (Chip, E);
   end Poll;

   procedure Open_Endpoint
     (C : in out Controller; E : Endpoint; Kind : Transfer_Type;
      Size : Packet_Length) is
   begin
      UDC.Open (Chip, E, Kind, Size);
   end Open_Endpoint;

   procedure Send
     (C : in out Controller; N : Endpoint_Number; Data : Byte_Array) is
   begin
      UDC.Send (Chip, N, Data);
   end Send;

   procedure Arm (C : in out Controller; N : Endpoint_Number) is
   begin
      UDC.Arm (Chip, N);
   end Arm;

   procedure Take
     (C : in out Controller; N : Endpoint_Number;
      Data : out Byte_Array; Count : out Packet_Length) is
   begin
      UDC.Take (Chip, N, Data, Count);
   end Take;

   procedure Stall
     (C : in out Controller; E : Endpoint; On : Boolean) is
   begin
      UDC.Stall (Chip, E, On);
   end Stall;

   procedure Set_Address (C : in out Controller; A : Device_Address) is
   begin
      UDC.Set_Address (Chip, A);
   end Set_Address;

   procedure Connect (C : in out Controller; On : Boolean) is
   begin
      UDC.Connect (Chip, On);
   end Connect;

   function Frame return Natural is (UDC.Frame (Chip));
   function Errors return Natural is (UDC.Errors (Chip));
   function Line_State return Natural is (UDC.Line_State (Chip));
end USB_Port;
