--  SPDX-License-Identifier: Apache-2.0
package body Pipes is
   procedure Read
     (S : in out Pipe; Data : out Byte_Array; Got : out Natural;
      Stat : out Net_Status) is
   begin
      Data := [others => 0];
      Got := 0;
      if not S.Open then
         Stat := Connection_Closed;
         return;
      end if;
      Got := Natural'Min (Natural'Min (Data'Length, S.In_Length),
                          S.Read_Limit);
      if Got = 0 then
         Stat := Would_Block;
         return;
      end if;
      Data (Data'First .. Data'First + Got - 1) :=
        S.Input (S.In_First .. S.In_First + Got - 1);
      S.In_First := S.In_First + Got;
      S.In_Length := S.In_Length - Got;
      Stat := Ok;
   end Read;

   procedure Write
     (S : in out Pipe; Data : Byte_Array; Sent : out Natural;
      Stat : out Net_Status) is
   begin
      Sent := 0;
      if not S.Open then
         Stat := Connection_Closed;
         return;
      end if;
      Sent := Natural'Min (Natural'Min (Data'Length, S.Write_Limit),
                           S.Output'Length - S.Out_Length);
      if Sent = 0 then
         Stat := Would_Block;
         return;
      end if;
      S.Output (S.Out_Length .. S.Out_Length + Sent - 1) :=
        Data (Data'First .. Data'First + Sent - 1);
      S.Out_Length := S.Out_Length + Sent;
      Stat := Ok;
   end Write;

   procedure Feed (S : in out Pipe; Data : Byte_Array) is
   begin
      if S.In_Length = 0 then
         S.In_First := 0;
      end if;
      S.Input (S.In_First + S.In_Length
               .. S.In_First + S.In_Length + Data'Length - 1) := Data;
      S.In_Length := S.In_Length + Data'Length;
   end Feed;

   function Take (S : in out Pipe) return Byte_Array is
      R : constant Byte_Array := S.Output (0 .. S.Out_Length - 1);
   begin
      S.Out_Length := 0;
      return R;
   end Take;
end Pipes;
