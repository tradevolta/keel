--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.W5500_Frames
  with SPARK_Mode
is
   procedure Put_Header
     (Frame : in out Byte_Array; Address : Unsigned_16; Ctl : Byte) is
   begin
      Frame (Frame'First)     := Byte (Shift_Right (Address, 8));
      Frame (Frame'First + 1) := Byte (Address and 16#FF#);
      Frame (Frame'First + 2) := Ctl;
   end Put_Header;

   function Total (S : Split) return Natural is
      Sum : Natural := 0;
   begin
      for N in Socket_Number loop
         pragma Loop_Invariant (Sum <= 16 * N);
         Sum := Sum + S (N);
      end loop;
      return Sum;
   end Total;

   procedure Parse_UDP_Header
     (H : Byte_Array; From : out IPv4_Address; Port : out Port_Number;
      Length : out Natural) is
      F : constant Natural := H'First;
   begin
      From := [H (F), H (F + 1), H (F + 2), H (F + 3)];
      Port := Port_Number (U16_Of (H (F + 4), H (F + 5)));
      Length := Natural (U16_Of (H (F + 6), H (F + 7)));
   end Parse_UDP_Header;
end Keel.Net.W5500_Frames;
