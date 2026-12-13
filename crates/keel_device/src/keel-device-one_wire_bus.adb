--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.One_Wire_Bus
  with SPARK_Mode => Off
is
   use type Keel.OneWire.Status;

   procedure Wire_Reset
     (H : in out One_Wire_Handle'Class; Present : out Boolean;
      Stat : out Keel.OneWire.Status)
   is
      S : Keel.Device.Status;
   begin
      H.Reset (Present, S);
      Stat := (if S = Ok then Keel.OneWire.Ok else H.Last_Bus);
   end Wire_Reset;

   procedure Wire_Touch
     (H : in out One_Wire_Handle'Class; Bit : Boolean;
      Got : out Boolean; Stat : out Keel.OneWire.Status)
   is
      S : Keel.Device.Status;
   begin
      H.Touch_Bit (Bit, Got, S);
      Stat := (if S = Ok then Keel.OneWire.Ok else H.Last_Bus);
   end Wire_Touch;

   --  Keep the bus's result, and give the device layer's
   procedure Finish
     (H : in out One_Wire_Handle'Class; W : Keel.OneWire.Status;
      Stat : out Keel.Device.Status) is
   begin
      H.Last_Bus := W;
      Stat := (if W = Keel.OneWire.Ok then Ok else Io_Error);
   end Finish;

   procedure Read_Bit
     (H : in out One_Wire_Handle'Class; Bit : out Boolean;
      Stat : out Keel.Device.Status)
   is
      W : Keel.OneWire.Status;
   begin
      Bit := False;
      if not H.Opened then
         Stat := Not_Open;
         return;
      end if;
      Wire_Touch (H, True, Bit, W);
      Finish (H, W, Stat);
   end Read_Bit;

   procedure Write_Byte
     (H : in out One_Wire_Handle'Class; Value : Byte;
      Stat : out Keel.Device.Status)
   is
      W : Keel.OneWire.Status;
   begin
      if not H.Opened then
         Stat := Not_Open;
         return;
      end if;
      Proto.Write_Byte (H, Value, W);
      Finish (H, W, Stat);
   end Write_Byte;

   procedure Read_Byte
     (H : in out One_Wire_Handle'Class; Value : out Byte;
      Stat : out Keel.Device.Status)
   is
      W : Keel.OneWire.Status;
   begin
      Value := 0;
      if not H.Opened then
         Stat := Not_Open;
         return;
      end if;
      Proto.Read_Byte (H, Value, W);
      Finish (H, W, Stat);
   end Read_Byte;

   procedure Write
     (H : in out One_Wire_Handle'Class; Data : Byte_Array;
      Stat : out Keel.Device.Status)
   is
      W : Keel.OneWire.Status;
   begin
      if not H.Opened then
         Stat := Not_Open;
         return;
      end if;
      Proto.Write (H, Data, W);
      Finish (H, W, Stat);
   end Write;

   procedure Read
     (H : in out One_Wire_Handle'Class; Data : out Byte_Array;
      Stat : out Keel.Device.Status)
   is
      W : Keel.OneWire.Status;
   begin
      Data := [others => 0];
      if not H.Opened then
         Stat := Not_Open;
         return;
      end if;
      Proto.Read (H, Data, W);
      Finish (H, W, Stat);
   end Read;

   procedure Select_Device
     (H : in out One_Wire_Handle'Class; ROM : ROM_Code;
      Stat : out Keel.Device.Status)
   is
      W : Keel.OneWire.Status;
   begin
      if not H.Opened then
         Stat := Not_Open;
         return;
      end if;
      Proto.Select_Device (H, ROM, W);
      Finish (H, W, Stat);
   end Select_Device;

   procedure Select_All
     (H : in out One_Wire_Handle'Class; Stat : out Keel.Device.Status)
   is
      W : Keel.OneWire.Status;
   begin
      if not H.Opened then
         Stat := Not_Open;
         return;
      end if;
      Proto.Select_All (H, W);
      Finish (H, W, Stat);
   end Select_All;

   procedure Find_Next
     (H : in out One_Wire_Handle'Class;
      S : in out Search_State;
      ROM : out ROM_Code;
      Found : out Boolean;
      Stat : out Keel.Device.Status)
   is
      W : Keel.OneWire.Status;
   begin
      ROM := [others => 0];
      Found := False;
      if not H.Opened then
         Stat := Not_Open;
         return;
      end if;
      Proto.Next (H, S.S, ROM, Found, W);
      --  The end of the search is not an error
      if not Found and then W = Keel.OneWire.No_Device then
         H.Last_Bus := W;
         Stat := Ok;
      else
         Finish (H, W, Stat);
      end if;
   end Find_Next;

   function Is_Open (H : One_Wire_Handle'Class) return Boolean is
     (H.Opened);

   function Last_Bus_Status
     (H : One_Wire_Handle'Class) return Keel.OneWire.Status
   is (H.Last_Bus);
end Keel.Device.One_Wire_Bus;
