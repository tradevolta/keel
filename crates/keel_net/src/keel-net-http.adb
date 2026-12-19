--  SPDX-License-Identifier: Apache-2.0
with Interfaces; use Interfaces;

package body Keel.Net.HTTP
  with SPARK_Mode
is
   subtype LL is Long_Long_Integer;

   function Lower (B : Byte) return Byte is
     (if B in 65 .. 90 then B + 32 else B);

   function Is_TChar (B : Byte) return Boolean is
     (B in 16#21# .. 16#7E#
      and then B not in Character'Pos ('(') | Character'Pos (')')
        | Character'Pos ('<') | Character'Pos ('>') | Character'Pos ('@')
        | Character'Pos (',') | Character'Pos (';') | Character'Pos (':')
        | 16#5C# | Character'Pos ('"') | Character'Pos ('/')
        | Character'Pos ('[') | Character'Pos (']') | Character'Pos ('?')
        | Character'Pos ('=') | Character'Pos ('{') | Character'Pos ('}'));

   --  Input (Input'First + K) without overflow: K < Input'Length
   function At_Pos (Input : Byte_Array; K : Natural) return Byte is
     (Input (Input'First + K))
     with Pre => K < Input'Length;

   --  Length of the line ending at the first LF, its LF included;
   --  0 when Input has no LF yet
   function Line_End (Input : Byte_Array) return Natural
     with Post => Line_End'Result <= Input'Length
   is
   begin
      for K in 0 .. Input'Length - 1 loop
         if At_Pos (Input, K) = 10 then
            return K + 1;
         end if;
      end loop;
      return 0;
   end Line_End;

   --  The line Input (.. Line_End - 1) without its CRLF or LF
   function Content_End (Input : Byte_Array; Line_End : Positive)
     return Natural
     with Pre  => Line_End <= Input'Length,
          Post => Content_End'Result < Line_End
   is
   begin
      if Line_End >= 2 and then At_Pos (Input, Line_End - 2) = 13 then
         return Line_End - 2;
      end if;
      return Line_End - 1;
   end Content_End;

   function Equals_CI
     (Input : Byte_Array; First, Length : Natural; Name : String)
      return Boolean
     with Pre => First <= Input'Length
                 and then Length <= Input'Length - First
   is
   begin
      if Length /= Name'Length then
         return False;
      end if;
      for K in 0 .. Length - 1 loop
         pragma Loop_Invariant (K < Name'Length);
         if Lower (At_Pos (Input, First + K))
           /= Lower (Character'Pos (Name (Name'First + K)))
         then
            return False;
         end if;
      end loop;
      return True;
   end Equals_CI;

   ----------------------------------------------------------------

   procedure Parse_Status_Line
     (Input : Byte_Array; Code : out Natural; Minor : out Natural;
      Last : out Natural; Stat : out Parse_Status)
   is
      LE, CE, K : Natural;
      Value : Natural := 0;
   begin
      Code := 0;
      Minor := 0;
      Last := 0;
      LE := Line_End (Input);
      if LE = 0 then
         --  Longer than any buffer that holds it: still Incomplete,
         --  the client bounds the buffer
         Stat := Incomplete;
         return;
      end if;
      CE := Content_End (Input, LE);
      Last := Input'First + LE - 1;
      --  "HTTP/1.x " is 9 bytes, then 3 digits
      if CE < 12
        or else not Equals_CI (Input, 0, 5, "HTTP/")
        or else At_Pos (Input, 5) /= Character'Pos ('1')
        or else At_Pos (Input, 6) /= Character'Pos ('.')
        or else At_Pos (Input, 7) not in 48 .. 49
        or else At_Pos (Input, 8) /= 32
        or else At_Pos (Input, 9) not in 48 .. 57
        or else At_Pos (Input, 10) not in 48 .. 57
        or else At_Pos (Input, 11) not in 48 .. 57
      then
         Stat := Malformed;
         return;
      end if;
      Minor := Natural (At_Pos (Input, 7) - 48);
      Value := 100 * Natural (At_Pos (Input, 9) - 48)
        + 10 * Natural (At_Pos (Input, 10) - 48)
        + Natural (At_Pos (Input, 11) - 48);
      K := 12;
      if Value < 100
        or else (K < CE and then At_Pos (Input, K) /= 32)
      then
         Stat := Malformed;
         return;
      end if;
      --  reason-phrase: HTAB, SP, VCHAR, obs-text
      if K < CE then
         K := K + 1;
      end if;
      while K < CE loop
         pragma Loop_Invariant (K in 9 .. CE);
         if (At_Pos (Input, K) < 32 and then At_Pos (Input, K) /= 9)
           or else At_Pos (Input, K) = 127
         then
            Stat := Malformed;
            return;
         end if;
         K := K + 1;
      end loop;
      Code := Value;
      Stat := Ok;
   end Parse_Status_Line;

   --  One field line, offsets From .. CE - 1 of Input
   procedure Parse_Field
     (Input : Byte_Array; From, CE : Natural;
      Content_Length : in out LL; Has_CL, Chunked, Has_TE : in out Boolean;
      Stat : out Parse_Status)
     with Pre  => From <= CE and then CE <= Input'Length
                  and then Content_Length in -1 .. Max_Body_Length,
          Post => Content_Length in -1 .. Max_Body_Length
   is
      Colon : Natural := From;
      V_First, V_Last : Natural;
      Value : LL := 0;
   begin
      Stat := Malformed;
      if From < CE and then At_Pos (Input, From) in 9 | 32 then
         return;                                   --  obs-fold
      end if;
      while Colon < CE and then At_Pos (Input, Colon) /= Character'Pos (':')
      loop
         pragma Loop_Invariant (Colon in From .. CE);
         if not Is_TChar (At_Pos (Input, Colon)) then
            return;
         end if;
         Colon := Colon + 1;
      end loop;
      if Colon = From or else Colon = CE then
         return;                                   --  empty name, no colon
      end if;
      V_First := Colon + 1;
      V_Last := CE;
      while V_First < V_Last and then At_Pos (Input, V_First) in 9 | 32 loop
         pragma Loop_Invariant (V_First in Colon + 1 .. V_Last);
         V_First := V_First + 1;
      end loop;
      while V_Last > V_First and then At_Pos (Input, V_Last - 1) in 9 | 32
      loop
         pragma Loop_Invariant (V_Last in V_First .. CE);
         V_Last := V_Last - 1;
      end loop;
      for K in V_First .. V_Last - 1 loop
         if (At_Pos (Input, K) < 32 and then At_Pos (Input, K) /= 9)
           or else At_Pos (Input, K) = 127
         then
            return;
         end if;
      end loop;

      if Equals_CI (Input, From, Colon - From, "Content-Length") then
         if V_First = V_Last then
            return;
         end if;
         for K in V_First .. V_Last - 1 loop
            pragma Loop_Invariant (Value in 0 .. Max_Body_Length);
            if At_Pos (Input, K) not in 48 .. 57 then
               --  A list "1, 1" is not accepted
               return;
            end if;
            declare
               Digit : constant LL := LL (At_Pos (Input, K) - 48);
            begin
               if Value > (Max_Body_Length - Digit) / 10 then
                  return;
               end if;
               Value := Value * 10 + Digit;
            end;
         end loop;
         if Has_CL and then Content_Length /= Value then
            return;
         end if;
         Content_Length := Value;
         Has_CL := True;
      elsif Equals_CI (Input, From, Colon - From, "Transfer-Encoding") then
         if not Equals_CI (Input, V_First, V_Last - V_First, "chunked") then
            return;
         end if;
         Chunked := True;
         Has_TE := True;
      end if;
      Stat := Ok;
   end Parse_Field;

   procedure Parse_Headers
     (Input : Byte_Array; Content_Length : out LL;
      Chunked : out Boolean; Last : out Natural; Stat : out Parse_Status)
   is
      Pos : Natural := 0;
      LE, CE : Natural;
      CL : LL := -1;
      Has_CL, TE, Has_TE : Boolean := False;
      FS : Parse_Status;
   begin
      Content_Length := -1;
      Chunked := False;
      Last := 0;
      loop
         pragma Loop_Invariant (Pos <= Input'Length);
         pragma Loop_Invariant (CL in -1 .. Max_Body_Length);
         pragma Loop_Variant (Increases => Pos);
         if Pos = Input'Length then
            Stat := Incomplete;
            return;
         end if;
         LE := Line_End (Input (Input'First + Pos .. Input'Last));
         if LE = 0 then
            Stat := Incomplete;
            return;
         end if;
         CE := Content_End (Input (Input'First + Pos .. Input'Last), LE);
         if CE = 0 then
            --  The empty line ends the section
            if Has_CL and then Has_TE then
               Stat := Malformed;
               return;
            end if;
            Content_Length := CL;
            Chunked := TE;
            Last := Input'First + Pos + LE - 1;
            Stat := Ok;
            return;
         end if;
         Parse_Field (Input, Pos, Pos + CE, CL, Has_CL, TE, Has_TE, FS);
         if FS /= Ok then
            Stat := Malformed;
            return;
         end if;
         Pos := Pos + LE;
      end loop;
   end Parse_Headers;

   function Hex (B : Byte) return Integer is
     (if B in 48 .. 57 then Integer (B) - 48
      elsif B in 65 .. 70 then Integer (B) - 55
      elsif B in 97 .. 102 then Integer (B) - 87
      else -1);

   procedure Parse_Chunk_Size
     (Input : Byte_Array; Size : out LL; Last : out Natural;
      Stat : out Parse_Status)
   is
      LE, CE, K : Natural;
      Value : LL := 0;
      Count : Natural := 0;
   begin
      Size := 0;
      Last := 0;
      LE := Line_End (Input);
      if LE = 0 then
         Stat := Incomplete;
         return;
      end if;
      CE := Content_End (Input, LE);
      Last := Input'First + LE - 1;
      K := 0;
      while K < CE and then Hex (At_Pos (Input, K)) >= 0 loop
         pragma Loop_Invariant (K in 0 .. CE);
         pragma Loop_Invariant (Count = K);
         pragma Loop_Invariant (Value in 0 .. Max_Body_Length);
         declare
            Digit : constant LL := LL (Hex (At_Pos (Input, K)));
         begin
            if Value > (Max_Body_Length - Digit) / 16 then
               Stat := Malformed;
               return;
            end if;
            Value := Value * 16 + Digit;
         end;
         Count := Count + 1;
         K := K + 1;
      end loop;
      if Count = 0 then
         Stat := Malformed;
         return;
      end if;
      --  chunk-ext: *( BWS ";" BWS ext-name ... ), skipped but bounded
      while K < CE and then At_Pos (Input, K) in 9 | 32 loop
         pragma Loop_Invariant (K in 0 .. CE);
         K := K + 1;
      end loop;
      if K < CE and then At_Pos (Input, K) /= Character'Pos (';') then
         Stat := Malformed;
         return;
      end if;
      while K < CE loop
         pragma Loop_Invariant (K in 0 .. CE);
         if (At_Pos (Input, K) < 32 and then At_Pos (Input, K) /= 9)
           or else At_Pos (Input, K) = 127
         then
            Stat := Malformed;
            return;
         end if;
         K := K + 1;
      end loop;
      Size := Value;
      Stat := Ok;
   end Parse_Chunk_Size;

   ----------------------------------------------------------------
   --  The client
   ----------------------------------------------------------------

   function Rank (P : Phase) return Natural is
     (case P is
        when P_Status     => 8,
        when P_Headers    => 7,
        when P_Chunk_Size => 6,
        when P_Chunk_Data => 5,
        when P_Body       => 4,
        when P_Chunk_CRLF => 3,
        when P_Trailers   => 2,
        when others       => 0);

   function Data_Of (C : Client; First, Last : Natural) return Byte_Array is
     (C.Rx (First .. Last));

   procedure Fail (C : in out Client; Why : Net_Status; Stat : out Net_Status)
     with Pre  => Valid (C) and then Why /= Ok and then not C.Held,
          Post => Valid (C) and then C.State = P_Failed
                  and then not C.Held
                  and then C.Rx_Length = C.Rx_Length'Old
   is
   begin
      C.State := P_Failed;
      C.Error := Why;
      Stat := Why;
   end Fail;

   --  Remove the first N received bytes
   procedure Drop (C : in out Client; N : Natural)
     with Pre  => Valid (C) and then N <= C.Rx_Length and then not C.Held,
          Post => Valid (C) and then C.Rx_Length = C.Rx_Length'Old - N
                  and then not C.Held
                  and then C.State = C.State'Old
                  and then C.Error = C.Error'Old
                  and then C.Code = C.Code'Old
                  and then C.Received = C.Received'Old
                  and then C.Left = C.Left'Old
   is
      Left : constant Natural := C.Rx_Length - N;
   begin
      if N > 0 then
         for K in 1 .. Left loop
            C.Rx (K) := C.Rx (K + N);
         end loop;
         C.Rx_Length := Left;
         C.Held_Size := 0;
      end if;
   end Drop;

   procedure Release (C : in out Client) is
      N : Natural;
   begin
      if C.Held then
         N := C.Held_Size;
         C.Held := False;
         C.Held_Size := 0;
         Drop (C, N);
      end if;
   end Release;

   procedure Clear (C : in out Client) is
   begin
      C.State := P_Idle;
      C.Rx_Length := 0;
      C.Tx_Length := 0;
      C.Tx_Sent := 0;
      C.Verb := GET;
      C.Code := 0;
      C.Framing := No_Body;
      C.Length := 0;
      C.Left := 0;
      C.Received := 0;
      C.Head_Parsed := False;
      C.Held := False;
      C.Held_Size := 0;
      C.Error := Ok;
   end Clear;

   procedure Reset (C : in out Client) is
   begin
      Clear (C);
   end Reset;

   function Clean_Token (S : String) return Boolean is
     (S'Length > 0
      and then (for all Ch of S =>
                  Character'Pos (Ch) > 32 and then Character'Pos (Ch) < 127));

   function Clean_Headers (S : String) return Boolean is
   begin
      if S'Length = 0 then
         return True;
      end if;
      if S'Length < 2 or else S (S'Last - 1) /= ASCII.CR
        or else S (S'Last) /= ASCII.LF
      then
         return False;
      end if;
      for K in S'Range loop
         declare
            Ch : constant Character := S (K);
         begin
            if Ch = ASCII.CR then
               if K = S'Last or else S (K + 1) /= ASCII.LF then
                  return False;
               end if;
            elsif Ch = ASCII.LF then
               if K = S'First or else S (K - 1) /= ASCII.CR then
                  return False;
               end if;
            elsif (Character'Pos (Ch) < 32 and then Ch /= ASCII.HT)
              or else Character'Pos (Ch) = 127
            then
               return False;
            end if;
         end;
      end loop;
      return True;
   end Clean_Headers;

   --  Extra_Headers must not set the framing or routing headers
   function Reserved_Header (S : String) return Boolean is
      Line_Start : Boolean := True;
   begin
      for K in S'Range loop
         if Line_Start then
            declare
               function Starts (Name : String) return Boolean is
               begin
                  if S'Last - K + 1 < Name'Length then
                     return False;
                  end if;
                  for J in Name'Range loop
                     if Character'Pos (S (K + (J - Name'First))) >= 128
                       or else Lower (Character'Pos (S (K + (J - Name'First))))
                               /= Character'Pos (Name (J))
                     then
                        return False;
                     end if;
                  end loop;
                  return True;
               end Starts;
            begin
               if Starts ("host:") or else Starts ("connection:")
                 or else Starts ("content-length:")
                 or else Starts ("transfer-encoding:")
               then
                  return True;
               end if;
            end;
         end if;
         Line_Start := S (K) = ASCII.LF;
      end loop;
      return False;
   end Reserved_Header;

   procedure Start
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Verb : Method; Host : String; Path : String; Stat : out Net_Status;
      Body_Data : Byte_Array := No_Body_Data;
      Extra_Headers : String := "")
   is
      Pos : Natural := 0;
      Need : Natural;
      Tx_Copy : Byte_Array := C.Tx;

      procedure Put (B : Byte)
        with Pre  => Pos < Tx_Copy'Length,
             Post => Pos = Pos'Old + 1
      is
      begin
         Tx_Copy (Tx_Copy'First + Pos) := B;
         Pos := Pos + 1;
      end Put;

      procedure Put_Text (S : String)
        with Pre  => S'Length <= Tx_Copy'Length - Pos,
             Post => Pos = Pos'Old + S'Length
      is
      begin
         for K in Natural range 0 .. S'Length - 1 loop
            pragma Loop_Invariant (Pos = Pos'Loop_Entry + K);
            Put (Character'Pos (S (S'First + K)));
         end loop;
      end Put_Text;

      Image : String (1 .. 20) := [others => '0'];
      Img_First : Natural;
      N : Natural;
   begin
      if C.State not in P_Idle | P_Complete | P_Failed then
         Stat := In_Use;
         return;
      elsif not Stream.Is_Open then
         Stat := Not_Connected;
         return;
      elsif not Clean_Token (Host) or else not Clean_Token (Path)
        or else not Clean_Headers (Extra_Headers)
        or else Reserved_Header (Extra_Headers)
        or else (Verb /= POST and then Body_Data'Length > 0)
        or else Body_Data'Length > Max_Body_Length
      then
         Stat := Invalid_Config;
         return;
      end if;

      --  Size: "GET " + path + " HTTP/1.1" CRLF + "Host: " + host CRLF
      --  + "Connection: close" CRLF + extra + body headers + CRLF + body
      if Path'Length > C.Tx_Size or else Host'Length > C.Tx_Size
        or else Extra_Headers'Length > C.Tx_Size
        or else Body_Data'Length > C.Tx_Size
      then
         Stat := No_Resources;
         return;
      end if;
      Need := 4 + Path'Length + 9 + 2 + 6 + Host'Length + 2 + 17 + 2
              + Extra_Headers'Length + 2;
      if Verb = HEAD then
         Need := Need + 1;
      elsif Verb = POST then
         Need := Need + 1 + 16 + 2 + 20 + Body_Data'Length;
      end if;
      if Need > C.Tx_Size then
         Stat := No_Resources;
         return;
      end if;

      Clear (C);
      pragma Assert (C.Tx_Sent = 0 and then not C.Held
                     and then C.Code = 0 and then C.Error = Ok);
      case Verb is
         when GET  => Put_Text ("GET ");
         when HEAD => Put_Text ("HEAD ");
         when POST => Put_Text ("POST ");
      end case;
      Put_Text (Path);
      Put_Text (" HTTP/1.1" & ASCII.CR & ASCII.LF & "Host: ");
      Put_Text (Host);
      Put_Text (ASCII.CR & ASCII.LF & "Connection: close" & ASCII.CR
                & ASCII.LF);
      Put_Text (Extra_Headers);
      if Verb = POST then
         Put_Text ("Content-Length: ");
         N := Body_Data'Length;
         if N = 0 then
            Put_Text ("0");
         else
            Img_First := Image'Last + 1;
            --  Natural has at most ten decimal digits
            Img_First := Img_First - 1;
            Image (Img_First) := Character'Val (48 + N mod 10);
            N := N / 10;
            if N > 0 then
               Img_First := Img_First - 1;
               Image (Img_First) := Character'Val (48 + N mod 10);
               N := N / 10;
            end if;
            if N > 0 then
               Img_First := Img_First - 1;
               Image (Img_First) := Character'Val (48 + N mod 10);
               N := N / 10;
            end if;
            if N > 0 then
               Img_First := Img_First - 1;
               Image (Img_First) := Character'Val (48 + N mod 10);
               N := N / 10;
            end if;
            if N > 0 then
               Img_First := Img_First - 1;
               Image (Img_First) := Character'Val (48 + N mod 10);
               N := N / 10;
            end if;
            if N > 0 then
               Img_First := Img_First - 1;
               Image (Img_First) := Character'Val (48 + N mod 10);
               N := N / 10;
            end if;
            if N > 0 then
               Img_First := Img_First - 1;
               Image (Img_First) := Character'Val (48 + N mod 10);
               N := N / 10;
            end if;
            if N > 0 then
               Img_First := Img_First - 1;
               Image (Img_First) := Character'Val (48 + N mod 10);
               N := N / 10;
            end if;
            if N > 0 then
               Img_First := Img_First - 1;
               Image (Img_First) := Character'Val (48 + N mod 10);
               N := N / 10;
            end if;
            if N > 0 then
               Img_First := Img_First - 1;
               Image (Img_First) := Character'Val (48 + N mod 10);
               N := N / 10;
            end if;
            Put_Text (Image (Img_First .. Image'Last));
         end if;
         Put_Text (ASCII.CR & ASCII.LF);
      end if;
      Put_Text (String'(ASCII.CR & ASCII.LF));
      for K in Natural range 0 .. Body_Data'Length - 1 loop
         pragma Loop_Invariant (Pos = Pos'Loop_Entry + K);
         Put (Body_Data (Body_Data'First + K));
      end loop;
      C.Tx := Tx_Copy;
      C.Tx_Length := Pos;
      C.Verb := Verb;
      C.State := P_Sending;
      pragma Assert (C.Rx_Length <= C.Rx_Size);
      pragma Assert (C.Tx_Length <= C.Tx_Size);
      pragma Assert (C.Tx_Sent <= C.Tx_Length);
      pragma Assert (C.Held_Size <= C.Rx_Length);
      pragma Assert (not C.Held);
      pragma Assert (C.Code = 0);
      pragma Assert (C.Error = Ok);
      Stat := Ok;
   end Start;

   --  Deliver up to Want body bytes from the front of Rx
   procedure Deliver (C : in out Client; Want : Natural; Stat : out Net_Status)
     with Pre  => Valid (C) and then not C.Held and then C.State = P_Body
                  and then Want <= C.Rx_Length
                  and then LL (Want) <= Max_Body_Length - C.Received,
          Post => Valid (C)
                  and then C.Left = C.Left'Old
                  and then (if Want > 0 then C.Held and then C.State = P_Body
                            else not C.Held)
   is
   begin
      if Want = 0 then
         Stat := Would_Block;
         return;
      end if;
      C.Held := True;
      C.Held_Size := Want;
      C.Received := C.Received + LL (Want);
      Stat := Ok;
   end Deliver;

   procedure Do_Status
     (C : in out Client; Closed : Boolean; Stat : out Net_Status;
      Continue : out Boolean)
     with Pre  => Valid (C) and then not C.Held
                  and then C.State = P_Status,
          Post => Valid (C)
                  and then (if Continue then not C.Held
                    and then C.State in P_Status | P_Headers | P_Body
                      | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF
                      | P_Trailers
                    and then C.Rx_Length * 16 + Rank (C.State)
                      < C.Rx_Length'Old * 16 + Rank (C.State'Old))
   is
      PS : Parse_Status;
      Code, Minor, Last : Natural;
   begin
      Stat := Ok;
      Continue := False;
               Parse_Status_Line (C.Rx (1 .. C.Rx_Length), Code, Minor,
                                  Last, PS);
               if PS = Incomplete then
                  if C.Rx_Length = C.Rx_Size then
                     Fail (C, No_Resources, Stat);
                  elsif Closed then
                     Fail (C, Connection_Closed, Stat);
                  else
                     Stat := Would_Block;
                  end if;
                  return;
               elsif PS /= Ok then
                  Fail (C, Protocol_Error, Stat);
                  return;
               end if;
               pragma Assert (Code in 100 .. 999);
               C.Code := Code;
               pragma Assert (Valid (C));
               pragma Assert (Last in 1 .. C.Rx_Length);
               Drop (C, Last);
               pragma Assert (not C.Held and then C.Error = Ok);
               pragma Assert (C.Rx_Length <= C.Rx_Size);
               C.State := P_Headers;
               pragma Assert (not C.Held);
               pragma Assert (C.Error = Ok);
               pragma Assert (C.Code in 100 .. 999);
               pragma Assert (Valid (C));
      Continue := C.State in P_Status | P_Headers | P_Body
        | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF | P_Trailers
        and then not C.Held;
   end Do_Status;

   procedure Do_Headers
     (C : in out Client; Closed : Boolean; Stat : out Net_Status;
      Continue : out Boolean)
     with Pre  => Valid (C) and then not C.Held
                  and then C.State = P_Headers,
          Post => Valid (C)
                  and then (if Continue then not C.Held
                    and then C.State in P_Status | P_Headers | P_Body
                      | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF
                      | P_Trailers
                    and then C.Rx_Length * 16 + Rank (C.State)
                      < C.Rx_Length'Old * 16 + Rank (C.State'Old))
   is
      PS : Parse_Status;
      Last : Natural;
      CL : LL;
      Is_Chunked : Boolean;
   begin
      Stat := Ok;
      Continue := False;
               Parse_Headers
                 (C.Rx (1 .. C.Rx_Length), CL, Is_Chunked, Last, PS);
               if PS = Incomplete then
                  if C.Rx_Length = C.Rx_Size then
                     Fail (C, No_Resources, Stat);
                  elsif Closed then
                     Fail (C, Connection_Closed, Stat);
                  else
                     Stat := Would_Block;
                  end if;
                  return;
               elsif PS /= Ok then
                  Fail (C, Protocol_Error, Stat);
                  return;
               end if;
               Drop (C, Last);
               C.Head_Parsed := True;
               if C.Code in 100 .. 199 then
                  C.Code := 0;
                  C.Head_Parsed := False;
                  C.State := P_Status;
               elsif C.Verb = HEAD or else C.Code in 204 | 304 then
                  C.Framing := No_Body;
                  C.State := P_Complete;
                  Stat := Ok;
                  return;
               elsif Is_Chunked then
                  C.Framing := Chunked;
                  C.State := P_Chunk_Size;
               elsif CL >= 0 then
                  C.Framing := Content_Length;
                  C.Length := CL;
                  C.Left := CL;
                  if CL = 0 then
                     C.State := P_Complete;
                     Stat := Ok;
                     return;
                  end if;
                  C.State := P_Body;
               else
                  C.Framing := Until_Close;
                  C.State := P_Body;
               end if;
      Continue := C.State in P_Status | P_Headers | P_Body
        | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF | P_Trailers
        and then not C.Held;
   end Do_Headers;

   procedure Do_Body
     (C : in out Client; Closed : Boolean; Stat : out Net_Status;
      Continue : out Boolean)
     with Pre  => Valid (C) and then not C.Held
                  and then C.State = P_Body,
          Post => Valid (C)
                  and then (if Continue then not C.Held
                    and then C.State in P_Status | P_Headers | P_Body
                      | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF
                      | P_Trailers
                    and then C.Rx_Length * 16 + Rank (C.State)
                      < C.Rx_Length'Old * 16 + Rank (C.State'Old))
   is
      Avail : Natural;
   begin
      Stat := Ok;
      Continue := False;
               if C.Framing = Chunked and then C.Left = 0 then
                  C.State := P_Chunk_CRLF;
               else
                  if C.Framing in Content_Length | Chunked
                    and then C.Left < LL (C.Rx_Length)
                  then
                     Avail := Natural (C.Left);
                  else
                     Avail := C.Rx_Length;
                  end if;
                  if LL (Avail) > Max_Body_Length - C.Received then
                     Avail := Natural (Max_Body_Length - C.Received);
                  end if;
                  if Avail > 0 then
                     declare
                        Want : constant Natural := Avail;
                        Left_Before : constant LL := C.Left;
                     begin
                        pragma Assert (Left_Before in 0 .. Max_Body_Length);
                        if C.Framing in Content_Length | Chunked then
                           pragma Assert (LL (Want) <= Left_Before);
                        end if;
                        Deliver (C, Want, Stat);
                        pragma Assert (C.Left = Left_Before);
                        if C.Framing in Content_Length | Chunked
                          and then LL (Want) <= Left_Before
                        then
                           C.Left := Left_Before - LL (Want);
                        end if;
                        pragma Assert (Valid (C));
                     end;
                     return;
                  end if;
                  if C.Framing = Content_Length then
                     if C.Left = 0 then
                        C.State := P_Complete;
                        Stat := Ok;
                        return;
                     end if;
                     if C.Received = Max_Body_Length then
                        Fail (C, No_Resources, Stat);
                        return;
                     end if;
                  elsif C.Received = Max_Body_Length and then Closed then
                     C.State := P_Complete;
                     Stat := Ok;
                     return;
                  elsif C.Received = Max_Body_Length then
                     Fail (C, No_Resources, Stat);
                     return;
                  end if;
                  if Closed then
                     if C.Framing = Until_Close then
                        C.State := P_Complete;
                        Stat := Ok;
                     else
                        Fail (C, Connection_Closed, Stat);
                     end if;
                     return;
                  end if;
                  Stat := Would_Block;
                  return;
               end if;
      Continue := C.State in P_Status | P_Headers | P_Body
        | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF | P_Trailers
        and then not C.Held;
   end Do_Body;

   procedure Do_Chunk_Size
     (C : in out Client; Closed : Boolean; Stat : out Net_Status;
      Continue : out Boolean)
     with Pre  => Valid (C) and then not C.Held
                  and then C.State = P_Chunk_Size,
          Post => Valid (C)
                  and then (if Continue then not C.Held
                    and then C.State in P_Status | P_Headers | P_Body
                      | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF
                      | P_Trailers
                    and then C.Rx_Length * 16 + Rank (C.State)
                      < C.Rx_Length'Old * 16 + Rank (C.State'Old))
   is
      PS : Parse_Status;
      Last : Natural;
      Size : LL;
   begin
      Stat := Ok;
      Continue := False;
               Parse_Chunk_Size (C.Rx (1 .. C.Rx_Length), Size, Last, PS);
               if PS = Incomplete then
                  if C.Rx_Length = C.Rx_Size then
                     Fail (C, No_Resources, Stat);
                  elsif Closed then
                     Fail (C, Connection_Closed, Stat);
                  else
                     Stat := Would_Block;
                  end if;
                  return;
               elsif PS /= Ok then
                  Fail (C, Protocol_Error, Stat);
                  return;
               end if;
               Drop (C, Last);
               if Size = 0 then
                  C.State := P_Trailers;
               else
                  C.Left := Size;
                  C.State := P_Chunk_Data;
               end if;
      Continue := C.State in P_Status | P_Headers | P_Body
        | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF | P_Trailers
        and then not C.Held;
   end Do_Chunk_Size;

   procedure Do_Chunk_Data
     (C : in out Client; Closed : Boolean; Stat : out Net_Status;
      Continue : out Boolean)
     with Pre  => Valid (C) and then not C.Held
                  and then C.State = P_Chunk_Data,
          Post => Valid (C)
                  and then (if Continue then not C.Held
                    and then C.State in P_Status | P_Headers | P_Body
                      | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF
                      | P_Trailers
                    and then C.Rx_Length * 16 + Rank (C.State)
                      < C.Rx_Length'Old * 16 + Rank (C.State'Old))
   is
      Avail : Natural;
   begin
      Stat := Ok;
      Continue := False;
               if C.Left < LL (C.Rx_Length) then
                  Avail := Natural (C.Left);
               else
                  Avail := C.Rx_Length;
               end if;
               if LL (Avail) > Max_Body_Length - C.Received then
                  Fail (C, No_Resources, Stat);
                  return;
               end if;
               if Avail > 0 then
                  C.Left := C.Left - LL (Avail);
                  C.State := P_Body;
                  Deliver (C, Avail, Stat);
                  return;
               end if;
               if C.Left = 0 then
                  C.State := P_Chunk_CRLF;
               elsif Closed then
                  Fail (C, Connection_Closed, Stat);
                  return;
               else
                  Stat := Would_Block;
                  return;
               end if;
      Continue := C.State in P_Status | P_Headers | P_Body
        | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF | P_Trailers
        and then not C.Held;
   end Do_Chunk_Data;

   procedure Do_Chunk_CRLF
     (C : in out Client; Closed : Boolean; Stat : out Net_Status;
      Continue : out Boolean)
     with Pre  => Valid (C) and then not C.Held
                  and then C.State = P_Chunk_CRLF,
          Post => Valid (C)
                  and then (if Continue then not C.Held
                    and then C.State in P_Status | P_Headers | P_Body
                      | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF
                      | P_Trailers
                    and then C.Rx_Length * 16 + Rank (C.State)
                      < C.Rx_Length'Old * 16 + Rank (C.State'Old))
   is
   begin
      Stat := Ok;
      Continue := False;
               if C.Rx_Length = 0 then
                  if Closed then
                     Fail (C, Connection_Closed, Stat);
                  else
                     Stat := Would_Block;
                  end if;
                  return;
               end if;
               if C.Rx (1) = 10 then
                  Drop (C, 1);
               elsif C.Rx (1) = 13 then
                  if C.Rx_Length < 2 then
                     if Closed then
                        Fail (C, Connection_Closed, Stat);
                     else
                        Stat := Would_Block;
                     end if;
                     return;
                  end if;
                  if C.Rx (2) /= 10 then
                     Fail (C, Protocol_Error, Stat);
                     return;
                  end if;
                  Drop (C, 2);
               else
                  Fail (C, Protocol_Error, Stat);
                  return;
               end if;
               C.State := P_Chunk_Size;
      Continue := C.State in P_Status | P_Headers | P_Body
        | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF | P_Trailers
        and then not C.Held;
   end Do_Chunk_CRLF;

   procedure Do_Trailers
     (C : in out Client; Closed : Boolean; Stat : out Net_Status;
      Continue : out Boolean)
     with Pre  => Valid (C) and then not C.Held
                  and then C.State = P_Trailers,
          Post => Valid (C)
                  and then (if Continue then not C.Held
                    and then C.State in P_Status | P_Headers | P_Body
                      | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF
                      | P_Trailers
                    and then C.Rx_Length * 16 + Rank (C.State)
                      < C.Rx_Length'Old * 16 + Rank (C.State'Old))
   is
      PS : Parse_Status;
      Last : Natural;
      CL : LL;
      Is_Chunked : Boolean;
   begin
      Stat := Ok;
      Continue := False;
               Parse_Headers
                 (C.Rx (1 .. C.Rx_Length), CL, Is_Chunked, Last, PS);
               if PS = Incomplete then
                  if C.Rx_Length = C.Rx_Size then
                     Fail (C, No_Resources, Stat);
                  elsif Closed then
                     Fail (C, Protocol_Error, Stat);
                  else
                     Stat := Would_Block;
                  end if;
                  return;
               elsif PS /= Ok then
                  Fail (C, Protocol_Error, Stat);
                  return;
               end if;
               Drop (C, Last);
               C.State := P_Complete;
               Stat := Ok;
   end Do_Trailers;

   procedure Handle_One
     (C : in out Client; Closed : Boolean; Stat : out Net_Status;
      Continue : out Boolean)
     with Pre  => Valid (C) and then not C.Held
                  and then C.State in P_Status | P_Headers | P_Body
                    | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF
                    | P_Trailers,
          Post => Valid (C)
                  and then (if Continue then not C.Held
                    and then C.State in P_Status | P_Headers | P_Body
                      | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF
                      | P_Trailers
                    and then C.Rx_Length * 16 + Rank (C.State)
                      < C.Rx_Length'Old * 16 + Rank (C.State'Old))
   is
   begin
      case C.State is
         when P_Status     => Do_Status (C, Closed, Stat, Continue);
         when P_Headers    => Do_Headers (C, Closed, Stat, Continue);
         when P_Body       => Do_Body (C, Closed, Stat, Continue);
         when P_Chunk_Size => Do_Chunk_Size (C, Closed, Stat, Continue);
         when P_Chunk_Data => Do_Chunk_Data (C, Closed, Stat, Continue);
         when P_Chunk_CRLF => Do_Chunk_CRLF (C, Closed, Stat, Continue);
         when P_Trailers   => Do_Trailers (C, Closed, Stat, Continue);
         when others       =>
            Stat := Ok;
            Continue := False;
      end case;
   end Handle_One;

   procedure Parse_Ready
     (C : in out Client; Closed : Boolean; Stat : out Net_Status)
     with Pre  => Valid (C) and then not C.Held
                  and then C.State in P_Status | P_Headers | P_Body
                    | P_Chunk_Size | P_Chunk_Data | P_Chunk_CRLF
                    | P_Trailers,
          Post => Valid (C)
   is
      Continue : Boolean;
   begin
      Stat := Ok;
      loop
         pragma Loop_Invariant (Valid (C));
         pragma Loop_Invariant (not C.Held);
         pragma Loop_Invariant
           (C.State in P_Status | P_Headers | P_Body | P_Chunk_Size
              | P_Chunk_Data | P_Chunk_CRLF | P_Trailers);
         pragma Loop_Variant
           (Decreases => C.Rx_Length * 16 + Rank (C.State));
         Handle_One (C, Closed, Stat, Continue);
         exit when not Continue;
      end loop;
   end Parse_Ready;

   procedure Step
     (C : in out Client; Stream : in out Stream_Handle'Class;
      Stat : out Net_Status)
   is
      Sent, Got : Natural;
      Closed : Boolean := False;
   begin
      if C.State = P_Idle then
         Stat := Not_Connected;
         return;
      elsif C.State = P_Failed then
         Stat := C.Error;
         return;
      elsif C.State = P_Complete then
         Stat := Ok;
         return;
      elsif C.Held then
         Stat := Ok;                --  release the piece first
         return;
      end if;

      --  Send the request
      if C.State = P_Sending then
         if C.Tx_Sent < C.Tx_Length then
            Stream.Write (C.Tx (C.Tx_Sent + 1 .. C.Tx_Length), Sent, Stat);
            if Stat = Would_Block then
               Stat := Ok;
            end if;
            if Stat /= Ok then
               Fail (C, Stat, Stat);
               return;
            end if;
            C.Tx_Sent := C.Tx_Sent + Sent;
         end if;
         if C.Tx_Sent < C.Tx_Length then
            Stat := Would_Block;
            return;
         end if;
         C.State := P_Status;
      end if;

      --  Read what has come, unless a whole line or piece is buffered
      if C.Rx_Length < C.Rx_Size then
         Stream.Read (C.Rx (C.Rx_Length + 1 .. C.Rx_Size), Got, Stat);
         if Stat = Ok then
            C.Rx_Length := C.Rx_Length + Got;
         elsif Stat = Connection_Closed then
            Closed := True;
         elsif Stat /= Would_Block then
            Fail (C, Stat, Stat);
            return;
         end if;
      end if;

      Parse_Ready (C, Closed, Stat);
   end Step;

   procedure Next_Body
     (C : Client; First, Last : out Natural; Found : out Boolean) is
   begin
      Found := C.Held;
      First := 1;
      Last := (if C.Held then C.Held_Size else 0);
   end Next_Body;
end Keel.Net.HTTP;
