--  SPDX-License-Identifier: Apache-2.0
--  Keel.Telephony.AT_Syntax: small command and unsolicited-result helpers.
--  Keel.AT_Replies already classifies response lines; this package
--  supplies the command tag needed by that classifier and the set of
--  URC prefixes a modem driver knows. A vendor command can use a User
--  purpose without adding its tag to the URC table.
package Keel.Telephony.AT_Syntax
  with Pure, SPARK_Mode
is
   Max_Line_Length : constant := 256;
   Max_Tag_Length : constant := 16;

   type URC_Kind is
     (No_URC, Other, SIM_Status, Circuit_Registration,
      Packet_Registration, Signal_Quality, SMS_Index, Call, Ready,
      Shutdown);

   --  Complete AT command, printable ASCII, starting with AT. Control
   --  characters and newlines cannot enter a modem command. Callers
   --  remain responsible for safe quoting of their own arguments.
   function Valid_Command (Command : String) return Boolean
     with Pre => Command'First in 1 .. Max_Line_Length
                and then Command'Last <= Max_Line_Length,
          Post => (if Valid_Command'Result then Command'Length >= 2);

   --  The response tag in AT+CPIN? is +CPIN; in AT$QCRMCALL=... it is
   --  $QCRMCALL. AT and ATE0 have no information tag. Tag is blank
   --  when Last is zero. Tag must have bounds 1 .. Max_Tag_Length.
   --  Too long or nonstandard tags are rejected,
   --  never truncated into a different command name.
   procedure Tag_Of
     (Command : String; Tag : out String; Last : out Natural;
      Found : out Boolean)
     with Pre  => Command'First in 1 .. Max_Line_Length
                   and then Tag'First = 1
                   and then Command'Length in 2 .. Max_Line_Length
                   and then Command'Last <= Max_Line_Length
                   and then Tag'Last = Max_Tag_Length,
          Post => Last <= Max_Tag_Length
                  and then (if not Found then Last = 0);

   function URC_Kind_Of (Line : String) return URC_Kind
     with Pre  => Line'First in 1 .. Max_Line_Length
                   and then Line'Last <= Max_Line_Length;

   --  Final results, prompts, blank lines and echoes are not URCs.
   function Is_Unsolicited (Line : String) return Boolean is
     (URC_Kind_Of (Line) /= No_URC)
     with Pre => Line'First in 1 .. Max_Line_Length
                and then Line'Last <= Max_Line_Length;
end Keel.Telephony.AT_Syntax;
