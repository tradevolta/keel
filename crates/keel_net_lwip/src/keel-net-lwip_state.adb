--  SPDX-License-Identifier: Apache-2.0
package body Keel.Net.LWIP_State
  with SPARK_Mode
is
   use type Link.MAC_Address;

   function Map_Shim_Code (Code : Integer) return Net_Status is
   begin
      case Code is
         when Shim_Ok          => return Ok;
         when Shim_Would_Block => return Would_Block;
         when Shim_No_Slot | Shim_No_Mem => return No_Resources;
         when Shim_Bad_Arg     => return Invalid_Config;
         when Shim_Not_Open    => return Not_Open;
         when Shim_In_Use      => return In_Use;
         when others           => return Io_Error;
      end case;
   end Map_Shim_Code;

   function Is_Valid_Config
     (Config : Settings; MAC : Link.MAC_Address) return Boolean is
   begin
      if MAC = Link.No_MAC then
         return False;
      end if;
      if Config.Mode = Static then
         return Config.Address /= Any_Address
           and then Config.Netmask /= Any_Address;
      end if;
      return True;
   end Is_Valid_Config;

   function Slot_Of_Index (Index : Integer) return Backend.Socket_Slot is
   begin
      if Index in 0 .. 7 then
         return Backend.Socket_Slot (Index + 1);
      end if;
      return Backend.No_Slot;
   end Slot_Of_Index;

   function Index_Of_Slot (Slot : Backend.Valid_Slot) return Integer is
     (Backend.Valid_Slot'Pos (Slot) - Backend.Valid_Slot'Pos (1));

   function Milliseconds_Of (Now : Keel.Time.Time)
     return Interfaces.Unsigned_32
   is
      Ms : constant Long_Long_Integer := Long_Long_Integer (Now) / 1_000;
   begin
      return Interfaces.Unsigned_32 (Ms mod 2**32);
   end Milliseconds_Of;

   function State_Of_Code (Code : Integer) return Backend.Socket_State is
   begin
      case Code is
         when 1 => return Backend.Opening;
         when 2 => return Backend.Listening;
         when 3 => return Backend.Connecting;
         when 4 => return Backend.Connected;
         when 5 => return Backend.Closing;
         when 6 => return Backend.Failed;
         when others => return Backend.Closed;
      end case;
   end State_Of_Code;

   function Reason_Of_Code (Code : Integer) return Net_Status is
   begin
      case Code is
         when 0  => return Ok;
         when 8  => return Timeout;
         when 10 => return Connection_Refused;
         when 13 => return Unreachable;
         when others => return Connection_Reset;
      end case;
   end Reason_Of_Code;

   function Link_Of_Code (Code : Integer) return Link_State is
   begin
      case Code is
         when 1 => return Link_Up;
         when 2 => return Address_Ready;
         when others => return Link_Down;
      end case;
   end Link_Of_Code;
end Keel.Net.LWIP_State;
