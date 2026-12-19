--  SPDX-License-Identifier: Apache-2.0
with Keel.AT_Replies;
use Keel.AT_Replies;
package body Keel.Telephony.AT_Syntax
  with SPARK_Mode
is
   function Starts_With (Text, Prefix : String) return Boolean is
     (Text'Length >= Prefix'Length
      and then (Prefix'Length = 0
                or else Text (Text'First .. Text'First - 1 + Prefix'Length)
                        = Prefix));

   function Valid_Command (Command : String) return Boolean is
   begin
      if Command'Length < 2
        or else Command (Command'First) /= 'A'
        or else Command (Command'First + 1) /= 'T'
      then
         return False;
      end if;
      for C of Command loop
         pragma Loop_Invariant (True);
         if Character'Pos (C) not in 16#20# .. 16#7E# then
            return False;
         end if;
      end loop;
      return True;
   end Valid_Command;

   procedure Tag_Of
     (Command : String; Tag : out String; Last : out Natural;
      Found : out Boolean)
   is
      K : Natural;
      Count : Natural := 0;
      Buffer : String (1 .. Max_Tag_Length) := [others => ' '];
   begin
      Tag := [others => ' '];
      Last := 0;
      Found := False;
      pragma Assert (Command'Last <= Max_Line_Length);
      K := Command'First + 2;
      if K > Command'Last then
         Found := True;
         return;
      end if;
      if Command (K) not in '+' | '$' | '%' | '&' then
         Found := True;
         return;
      end if;
      while K <= Command'Last loop
         pragma Loop_Invariant
           (Count <= Max_Tag_Length
            and then K in Command'First .. Command'Last);
         pragma Loop_Variant (Increases => K);
         if Command (K) in '=' | '?' | ';' then
            exit;
         end if;
         if Character'Pos (Command (K)) not in 16#20# .. 16#7E#
           or else Command (K) in '"' | ','
         then
            return;
         end if;
         if Count = Max_Tag_Length then
            return;
         end if;
         Count := Count + 1;
         Buffer (Count) := Command (K);
         if K = Command'Last then
            exit;
         end if;
         pragma Assert (K < Command'Last);
         K := K + 1;
      end loop;
      Last := Count;
      Found := Count > 0;
      if Count > 0 then
         Tag (1 .. Count) := Buffer (1 .. Count);
      end if;
   end Tag_Of;

   function URC_Kind_Of (Line : String) return URC_Kind is
   begin
      if Keel.AT_Replies.Classify (Line, "") /= Keel.AT_Replies.Unsolicited
        and then not Starts_With (Line, "NO CARRIER")
        and then Line /= "RING"
        and then Line /= "CONNECT"
        and then Line /= "RDY"
        and then Line /= "SMS DONE"
        and then Line /= "PB DONE"
        and then not Starts_With (Line, "NORMAL POWER DOWN")
        and then not Starts_With (Line, "POWERED DOWN")
      then
         return No_URC;
      end if;
      if Starts_With (Line, "+CPIN:") then
         return SIM_Status;
      elsif Starts_With (Line, "+CREG:") then
         return Circuit_Registration;
      elsif Starts_With (Line, "+CGREG:")
        or else Starts_With (Line, "+CEREG:")
      then
         return Packet_Registration;
      elsif Starts_With (Line, "+CSQ:") then
         return Signal_Quality;
      elsif Starts_With (Line, "+CMTI:")
        or else Starts_With (Line, "+CMT:")
        or else Starts_With (Line, "+CDS:")
      then
         return SMS_Index;
      elsif Starts_With (Line, "+CLIP:")
        or else Line = "RING"
        or else Starts_With (Line, "NO CARRIER")
        or else Line = "CONNECT"
      then
         return Call;
      elsif Line = "RDY" or else Line = "SMS DONE"
        or else Line = "PB DONE"
      then
         return Ready;
      elsif Starts_With (Line, "NORMAL POWER DOWN")
        or else Starts_With (Line, "POWERED DOWN")
      then
         return Shutdown;
      else
         return Other;
      end if;
   end URC_Kind_Of;
end Keel.Telephony.AT_Syntax;
