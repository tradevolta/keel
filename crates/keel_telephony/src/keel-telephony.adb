--  SPDX-License-Identifier: Apache-2.0
package body Keel.Telephony
  with SPARK_Mode
is
   procedure Parse_Number
     (Text : String; Max : Natural; Value : out Natural; Found : out Boolean)
   is
      K : Natural := Text'First;
   begin
      Value := 0;
      Found := False;
      if Text'Length = 0 then
         return;
      end if;
      while K <= Text'Last loop
         pragma Loop_Invariant
           (K in Text'First .. Text'Last
            and then Value <= Max
            and then Value < 10**8);
         pragma Loop_Variant (Increases => K);
         if Text (K) not in '0' .. '9' then
            return;
         end if;
         declare
            Digit : constant Natural := Character'Pos (Text (K)) - 48;
         begin
            if Digit > Max
              or else Value > (Max - Digit) / 10
            then
               return;
            end if;
            pragma Assert (Digit <= 9);
            pragma Assert (Value <= (Max - Digit) / 10);
            Value := Value * 10 + Digit;
         end;
         if K = Text'Last then
            Found := True;
            return;
         end if;
         K := K + 1;
      end loop;
   end Parse_Number;

   procedure Read_Field
     (Text : String; K : in out Natural; Max : Natural;
      Value : out Natural; Found : out Boolean; Separated : out Boolean)
     with Pre  => Text'First in 1 .. Max_Line_Length and then Text'Last <= Max_Line_Length
                   and then Max <= 99_999_999
                   and then K in Text'First .. Text'Last + 1,
          Post => K in Text'First .. Text'Last + 1
   is
      First : constant Natural := K;
      Last : Natural := First;
      Last_Found : Boolean;
   begin
      if First > Text'Last then
         Value := 0;
         Found := False;
         Separated := False;
         return;
      end if;
      loop
         pragma Loop_Invariant
           (First in 1 .. Text'Last
             and then Last in First .. Text'Last
             and then K in Last .. Text'Last + 1);
         exit when K > Text'Last or else Text (K) = ',';
         Last := K;
         if K = Text'Last then
            exit;
         end if;
         K := K + 1;
      end loop;
      pragma Assert (First <= Last);
      Parse_Number (Text (First .. Last), Max, Value, Last_Found);
      Found := Last_Found;
      Separated := K <= Text'Last and then Text (K) = ',';
      if Separated then
         pragma Assert (K < Text'Last + 1);
         K := K + 1;
      end if;
   end Read_Field;

   procedure Skip_Spaces (Text : String; K : in out Natural)
     with Pre  => Text'First in 1 .. Max_Line_Length and then Text'Last <= Max_Line_Length
                   and then K in Text'First .. Text'Last + 1,
          Post => K in Text'First .. Text'Last + 1
   is
   begin
      while K <= Text'Last and then Text (K) = ' ' loop
         pragma Loop_Invariant (K in Text'First .. Text'Last + 1);
         pragma Loop_Variant (Increases => K);
         K := K + 1;
      end loop;
   end Skip_Spaces;

   procedure Reject_Tag (K : out Natural; Open : out Boolean)
     with Post => K = 1 and then not Open
   is
   begin
      K := 1;
      Open := False;
   end Reject_Tag;

   procedure Open_Tag
     (Line : String; Tag : String; K : out Natural; Open : out Boolean)
     with Pre  => Line'First in 1 .. Max_Line_Length and then Line'Last <= Max_Line_Length
                   and then Tag'Last <= Max_Line_Length,
          Post => (if Open then K in Line'First .. Line'Last + 1
                            else K <= Max_Line_Length + 1)
   is
   begin
      if not Starts_With (Line, Tag) then
         Reject_Tag (K, Open);
         return;
      end if;
      if Line'Length <= Tag'Length then
         Reject_Tag (K, Open);
         return;
      end if;
      if Line (Line'First + Tag'Length) /= ':' then
         Reject_Tag (K, Open);
         return;
      end if;
      K := Line'First + Tag'Length + 1;
      Skip_Spaces (Line, K);
      Open := K <= Line'Last;
   end Open_Tag;

   function All_Spaces (Text : String) return Boolean is
     (for all C of Text => C = ' ');

   function SIM_Token (Text, Token : String) return Boolean is
     (Starts_With (Text, Token)
      and then (Text'Length = Token'Length
                or else All_Spaces (Text (Text'First + Token'Length
                                          .. Text'Last))));

   procedure Parse_SIM_Line
     (Line : String; SIM : out SIM_State; Found : out Boolean)
   is
      K : Natural;
   begin
      SIM := Unknown;
      Open_Tag (Line, "+CPIN", K, Found);
      if not Found then
         return;
      end if;
      Found := True;
      if SIM_Token (Line (K .. Line'Last), "READY") then
         SIM := Ready;
      elsif SIM_Token (Line (K .. Line'Last), "NOT INSERTED") then
         SIM := Missing;
      elsif Starts_With (Line (K .. Line'Last), "SIM PIN")
        or else Starts_With (Line (K .. Line'Last), "SIM PUK")
        or else Starts_With (Line (K .. Line'Last), "PH-")
      then
         SIM := Locked;
      end if;
   end Parse_SIM_Line;

   procedure Parse_Registration_Line
     (Line : String; Tag : String;
      Network : out Network_State; Found : out Boolean)
   is
      K : Natural;
      A, B : Natural;
      Have_A, After_A : Boolean;
      Have_B : Boolean := False;
      Status_Value : Natural;
   begin
      Network := Unknown;
      Open_Tag (Line, Tag, K, Found);
      if not Found then
         return;
      end if;
      Found := False;  --  A matching tag alone is not a valid status.
      Read_Field (Line, K, 5, A, Have_A, After_A);
      if not Have_A then
         return;
      end if;
      Status_Value := A;
      if After_A then
         --  Query form: <n>,<stat>. Notice form: <stat>,"<lac>","<ci>".
         --  Do not mistake the location code for a numeric status.
         if K > Line'Last or else Line (K) /= '"' then
            Read_Field (Line, K, 5, B, Have_B, After_A);
            if not Have_B then
               --  Notices may omit location fields, e.g. "1,,,7".
               --  An invalid numeric status still rejects a query reply.
               if A not in 1 .. 5 then
                  return;
               end if;
            end if;
            if Have_B then
               Status_Value := B;
            end if;
         end if;
      end if;
      pragma Unreferenced (K, Have_B, After_A);
      Found := Status_Value in 0 .. 5;
      case Status_Value is
         when 0 | 2 => Network := Searching;
         when 1 => Network := Home;
         when 3 => Network := Denied;
         when 5 => Network := Roaming;
         when others => null;
      end case;
   end Parse_Registration_Line;

   procedure Parse_Signal_Line
     (Line : String; Signal : out Signal_Quality; Found : out Boolean)
   is
      K : Natural;
      Level : Natural;
      Level_Found, After_Level : Boolean;
   begin
      Signal := Unknown_Signal;
      Open_Tag (Line, "+CSQ", K, Found);
      if not Found then
         return;
      end if;
      Read_Field (Line, K, 99, Level, Level_Found, After_Level);
      pragma Unreferenced (K, After_Level);
      Found := Level_Found;
      if Level_Found and then Level > 31 and then Level /= 99 then
         Found := False;
      elsif Level_Found and then Level <= 31 then
         Signal := (Valid => True, Level => Level);
      end if;
   end Parse_Signal_Line;
end Keel.Telephony;
