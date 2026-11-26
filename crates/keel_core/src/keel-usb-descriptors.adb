--  SPDX-License-Identifier: Apache-2.0
package body Keel.USB.Descriptors
  with SPARK_Mode
is
   function Encode (D : Device_Descriptor) return Device_Bytes is
     ([18, Device_Type, Low (D.USB_Version), High (D.USB_Version),
       D.Class, D.Subclass, D.Protocol, D.Max_Packet_0,
       Low (D.Vendor), High (D.Vendor), Low (D.Product),
       High (D.Product), Low (D.Release), High (D.Release),
       D.Manufacturer, D.Product_Name, D.Serial_Number,
       D.Configurations]);

   function Well_Formed (L : Item_List) return Boolean is
      Expected : Natural := 0;
      Seen     : array (Endpoint_Number, Direction) of Boolean :=
        [others => [others => False]];
   begin
      if L'Length = 0 or else L (L'First).Kind /= Configuration then
         return False;
      end if;
      for I in L'First + 1 .. L'Last loop
         case L (I).Kind is
            when Configuration =>
               return False;
            when Interface_Item =>
               if Expected /= 0 then
                  return False;
               end if;
               Expected := Natural (L (I).Endpoints);
            when Endpoint_Item =>
               if Expected = 0
                 or else L (I).Address.Number = 0
                 or else Seen (L (I).Address.Number, L (I).Address.Dir)
               then
                  return False;
               end if;
               Seen (L (I).Address.Number, L (I).Address.Dir) := True;
               Expected := Expected - 1;
            when others =>
               null;
         end case;
      end loop;
      return Expected = 0;
   end Well_Formed;

   subtype Item_Bytes is Byte_Array (0 .. 8);

   --  CS_INTERFACE (CDC 1.2, Table 12) and HID's two types (HID
   --  1.11, 7.1)
   CS_Interface : constant Byte := 16#24#;
   HID_Type     : constant Byte := 16#21#;
   Report_Type  : constant Byte := 16#22#;

   function Bytes_Of (I : Item) return Item_Bytes is
     (case I.Kind is
         when Configuration =>
           [9, Configuration_Type, 0, 0, 0, I.Value, I.Config_Name,
            16#80# + (if I.Self_Powered then 16#40# else 0)
            + (if I.Remote_Wakeup then 16#20# else 0),
            Byte (I.Max_Power / 2)],
         when Association =>
           [8, Association_Type, I.First_Interface, I.Interface_Count,
            I.Function_Class, I.Function_Sub, I.Function_Proto,
            I.Function_Name, 0],
         when Interface_Item =>
           [9, Interface_Type, I.Number, I.Alternate, I.Endpoints,
            I.Class, I.Subclass, I.Protocol, I.Name],
         when Endpoint_Item =>
           [7, Endpoint_Type, Address_Byte (I.Address),
            Transfer_Type'Pos (I.Transfer), Byte (I.Size), 0,
            I.Interval, 0, 0],
         when CDC_Header =>
           [5, CS_Interface, 16#00#, Low (I.CDC_Version),
            High (I.CDC_Version), 0, 0, 0, 0],
         when CDC_Call_Management =>
           [5, CS_Interface, 16#01#, I.Call_Capabilities,
            I.Data_Interface, 0, 0, 0, 0],
         when CDC_Abstract_Control =>
           [4, CS_Interface, 16#02#, I.ACM_Capabilities, 0, 0, 0, 0, 0],
         when CDC_Union =>
           [5, CS_Interface, 16#06#, I.Control_Interface,
            I.Subordinate, 0, 0, 0, 0],
         when HID_Descriptor =>
           [9, HID_Type, Low (I.HID_Version), High (I.HID_Version),
            I.Country, 1, Report_Type, Low (I.Report_Length),
            High (I.Report_Length)])
     with Post => Bytes_Of'Result (0) = Byte (Length_Of (I))
                  and then (if I.Kind = Configuration
                            then Bytes_Of'Result (1)
                                 = Configuration_Type);

   --  Sum grows with Upto
   procedure Sum_Grows (L : Item_List; A, B : Natural)
     with Ghost,
          Pre                => A <= B and then B <= L'Last
                                and then A + 1 >= L'First,
          Post               => Sum (L, A) <= Sum (L, B),
          Subprogram_Variant => (Decreases => B);

   procedure Sum_Grows (L : Item_List; A, B : Natural) is
   begin
      if B > A then
         Sum_Grows (L, A, B - 1);
      end if;
   end Sum_Grows;

   procedure Encode
     (L    : Item_List;
      Into : out Byte_Array;
      Last : out Natural)
   is
      Pos   : Natural := 0;
      Total : constant Natural := Total_Length (L);
   begin
      Into := [others => 0];
      for K in L'Range loop
         pragma Loop_Invariant (Pos = Sum (L, K - 1));
         pragma Loop_Invariant
           (if K > L'First then Into (0) = 9
                                and then Into (1) = Configuration_Type);
         Sum_Grows (L, K, L'Last);
         declare
            B   : constant Item_Bytes := Bytes_Of (L (K));
            Len : constant Positive := Length_Of (L (K));
         begin
            Into (Pos .. Pos + Len - 1) := B (0 .. Len - 1);
            Pos := Pos + Len;
         end;
      end loop;
      Into (2) := Low (Word (Total));
      Into (3) := High (Word (Total));
      Into (4) := Byte (Interfaces_In (L, L'Last));
      Last := Total - 1;
   end Encode;

   procedure Encode_String
     (Strings : String;
      Index   : Byte;
      Into    : out Byte_Array;
      Last    : out Natural;
      Found   : out Boolean)
   is
      N     : Natural := 1;
      First : Positive := Strings'First;
      Stop  : Positive;
   begin
      Into := [others => 0];
      Last := 0;
      Found := False;
      if Index = 0 then
         Into (0 .. 3) :=
           [4, String_Type, Low (English), High (English)];
         Last := 3;
         Found := True;
         return;
      end if;
      --  Find the Index-th piece of Strings
      while N < Natural (Index) loop
         pragma Loop_Invariant
           (First in Strings'First .. Strings'Last + 1);
         pragma Loop_Variant (Increases => N);
         loop
            exit when First > Strings'Last;
            exit when Strings (First) = Separator;
            pragma Loop_Invariant
              (First in Strings'First .. Strings'Last);
            pragma Loop_Variant (Increases => First);
            First := First + 1;
         end loop;
         if First > Strings'Last then
            return;
         end if;
         First := First + 1;
         N := N + 1;
      end loop;
      Stop := First;
      while Stop <= Strings'Last
        and then Strings (Stop) /= Separator
        and then Stop - First < Max_String_Length
      loop
         pragma Loop_Invariant
           (Stop in First .. Strings'Last
            and then Stop - First < Max_String_Length);
         pragma Loop_Variant (Increases => Stop);
         Into (2 + 2 * (Stop - First)) :=
           Byte (Character'Pos (Strings (Stop)) mod 128);
         Stop := Stop + 1;
      end loop;
      Last := 1 + 2 * (Stop - First);
      Into (0) := Byte (Last + 1);
      Into (1) := String_Type;
      Found := True;
   end Encode_String;
end Keel.USB.Descriptors;
