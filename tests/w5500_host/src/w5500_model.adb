--  SPDX-License-Identifier: Apache-2.0
package body W5500_Model is
   use type Keel.Bus.SPI.Byte_Array;
   subtype Memory is Keel.Bus.SPI.Byte_Array (0 .. 16_383);
   type Register_File is array (0 .. 16#3F#) of Byte;
   type Socket_Model is record
      Regs  : Register_File := [others => 0];
      Tx    : Memory := [others => 0];
      Rx    : Memory := [others => 0];
      Tx_RD : Unsigned_16 := 0;
      Rx_WR : Unsigned_16 := 0;
      Wire  : Keel.Bus.SPI.Byte_Array (0 .. 8191) := [others => 0];
      Wired : Natural := 0;
   end record;

   Common  : Register_File;
   Sockets : array (Socket) of Socket_Model;
   Link    : Boolean := False;
   Version : Byte := 16#04#;
   Frames  : Natural := 0;
   Head    : Keel.Bus.SPI.Byte_Array (0 .. 2) := [others => 0];
   Pos     : Natural := 0;

   function Get16 (R : Register_File; A : Natural) return Unsigned_16 is
     (Shift_Left (Unsigned_16 (R (A)), 8) or Unsigned_16 (R (A + 1)));
   procedure Put16 (R : in out Register_File; A : Natural; V : Unsigned_16) is
   begin
      R (A) := Byte (Shift_Right (V, 8));
      R (A + 1) := Byte (V and 16#FF#);
   end Put16;

   function Size (S : Socket; Reg : Natural) return Natural is
     (Natural (Sockets (S).Regs (Reg)) * 1024);
   function Tx_Size (S : Socket) return Natural is (Size (S, 16#1F#));
   function Rx_Size (S : Socket) return Natural is (Size (S, 16#1E#));

   procedure Power_On is
   begin
      Common := [others => 0];
      Common (16#2E#) := 16#B8#;
      for S in Socket loop
         Sockets (S).Regs := [others => 0];
         Sockets (S).Regs (16#1E#) := 2;
         Sockets (S).Regs (16#1F#) := 2;
         Sockets (S).Tx_RD := 0;
         Sockets (S).Rx_WR := 0;
         Sockets (S).Wired := 0;
      end loop;
   end Power_On;

   procedure Execute (S : Socket; Cmd : Byte) is
      M : Socket_Model renames Sockets (S);
   begin
      case Cmd is
         when 16#01# =>                                  --  OPEN
            M.Regs (3) := (case M.Regs (0) and 16#0F# is
                              when 1 => 16#13#, when 2 => 16#22#,
                              when others => 0);
         when 16#02# =>                                  --  LISTEN
            if M.Regs (3) = 16#13# then
               M.Regs (3) := 16#14#;
            end if;
         when 16#04# =>                                  --  CONNECT
            if M.Regs (3) = 16#13# then
               M.Regs (3) := 16#15#;
            end if;
         when 16#08# =>                                  --  DISCON
            M.Regs (3) := 0;
            M.Regs (2) := M.Regs (2) or 16#02#;
         when 16#10# =>                                  --  CLOSE
            M.Regs (3) := 0;
         when 16#20# =>                                  --  SEND
            declare
               WR : constant Unsigned_16 := Get16 (M.Regs, 16#24#);
            begin
               while M.Tx_RD /= WR loop
                  M.Wire (M.Wired) :=
                    M.Tx (Natural (M.Tx_RD) mod Tx_Size (S));
                  M.Wired := M.Wired + 1;
                  M.Tx_RD := M.Tx_RD + 1;
               end loop;
               M.Regs (2) := M.Regs (2) or 16#10#;      --  SEND_OK
            end;
         when others =>
            null;                                        --  RECV
      end case;
   end Execute;

   procedure Store (BSB : Natural; A : Unsigned_16; B : Byte) is
      S : constant Socket := BSB / 4;
   begin
      case BSB mod 4 is
         when 0 =>
            if A = 0 and then (B and 16#80#) /= 0 then
               Power_On;                                 --  MR.RST
            elsif A <= 16#3F# then
               Common (Natural (A)) := B;
            end if;
         when 1 =>
            if A = 1 then
               Execute (S, B);
            elsif A = 2 then
               Sockets (S).Regs (2) := Sockets (S).Regs (2) and not B;
            elsif A <= 16#3F# then
               Sockets (S).Regs (Natural (A)) := B;
            end if;
         when 2 =>
            Sockets (S).Tx (Natural (A) mod Tx_Size (S)) := B;
         when others =>
            Sockets (S).Rx (Natural (A) mod Rx_Size (S)) := B;
      end case;
   end Store;

   function Load (BSB : Natural; A : Unsigned_16) return Byte is
      S : constant Socket := BSB / 4;
      V : Unsigned_16;
   begin
      case BSB mod 4 is
         when 0 =>
            if A = 16#2E# then
               return 16#B8# or (if Link then 1 else 0);
            elsif A = 16#39# then
               return Version;
            elsif A <= 16#3F# then
               return Common (Natural (A));
            else
               return 0;
            end if;
         when 1 =>
            declare
               M : Socket_Model renames Sockets (S);
            begin
               case A is
                  when 16#20# | 16#21# =>                --  Sn_TX_FSR
                     V := Unsigned_16 (Tx_Size (S))
                          - (Get16 (M.Regs, 16#24#) - M.Tx_RD);
                  when 16#22# | 16#23# => V := M.Tx_RD;
                  when 16#26# | 16#27# =>                --  Sn_RX_RSR
                     V := M.Rx_WR - Get16 (M.Regs, 16#28#);
                  when 16#2A# | 16#2B# => V := M.Rx_WR;
                  when 16#01# => return 0;               --  command taken
                  when others =>
                     return (if A <= 16#3F# then M.Regs (Natural (A)) else 0);
               end case;
               return (if A mod 2 = 0 then Byte (Shift_Right (V, 8))
                       else Byte (V and 16#FF#));
            end;
         when 2 =>
            return Sockets (S).Tx (Natural (A) mod Tx_Size (S));
         when others =>
            return Sockets (S).Rx (Natural (A) mod Rx_Size (S));
      end case;
   end Load;

   function Step (B : Byte) return Byte is
      R : Byte := 0;
   begin
      if Pos < 3 then
         Head (Pos) := B;
      else
         declare
            A : constant Unsigned_16 :=
              Shift_Left (Unsigned_16 (Head (0)), 8) + Unsigned_16 (Head (1))
              + Unsigned_16 ((Pos - 3) mod 65_536);
            BSB : constant Natural := Natural (Head (2) / 8);
         begin
            if (Head (2) and 4) /= 0 then
               Store (BSB, A, B);
            else
               R := Load (BSB, A);
            end if;
         end;
      end if;
      Pos := Pos + 1;
      return R;
   end Step;

   procedure Acquire (D : in out Chip; Stat : out Keel.Status) is
      pragma Unreferenced (D);
   begin
      Pos := 0;
      Frames := Frames + 1;
      Stat := Keel.Ok;
   end Acquire;

   procedure Release (D : in out Chip) is
      pragma Unreferenced (D);
   begin
      Pos := 0;
   end Release;

   procedure Write (D : in out Chip; Data : Keel.Bus.SPI.Byte_Array) is
      pragma Unreferenced (D);
      Ignored : Byte;
   begin
      for B of Data loop
         Ignored := Step (B);
      end loop;
   end Write;

   procedure Exchange (D : in out Chip; Data : in out Keel.Bus.SPI.Byte_Array) is
      pragma Unreferenced (D);
   begin
      for B of Data loop
         B := Step (B);
      end loop;
   end Exchange;

   procedure Start_Stream
     (D : in out Chip; From : Keel.DMA.Region; Count : Positive;
      Stat : out Keel.Status) is
      pragma Unreferenced (D, From, Count);
   begin
      Stat := Keel.Not_Supported;
   end Start_Stream;

   procedure Finish_Stream (D : in out Chip; Done : out Keel.DMA.Receipt) is
   begin
      Done := D.Pending;
   end Finish_Stream;

   procedure Set_Link (Up : Boolean) is
   begin
      Link := Up;
   end Set_Link;

   procedure Set_Version (V : Byte) is
   begin
      Version := V;
   end Set_Version;

   function Common_Of (Address : Natural) return Byte is (Common (Address));
   function Register_Of (S : Socket; Address : Natural) return Byte is
     (Sockets (S).Regs (Address));
   function Register_16_Of (S : Socket; Address : Natural) return Unsigned_16
   is (Get16 (Sockets (S).Regs, Address));
   function Frames_Of return Natural is (Frames);

   procedure Peer_Accept (S : Socket) is
   begin
      Sockets (S).Regs (3) := 16#17#;
      Sockets (S).Regs (2) := Sockets (S).Regs (2) or 16#01#;
   end Peer_Accept;

   procedure Peer_Refuse (S : Socket) is
   begin
      Sockets (S).Regs (3) := 0;
   end Peer_Refuse;

   procedure Peer_Time_Out (S : Socket) is
   begin
      Sockets (S).Regs (3) := 0;
      Sockets (S).Regs (2) := Sockets (S).Regs (2) or 16#08#;
   end Peer_Time_Out;

   procedure Peer_Fin (S : Socket) is
   begin
      Sockets (S).Regs (3) := 16#1C#;
      Sockets (S).Regs (2) := Sockets (S).Regs (2) or 16#02#;
   end Peer_Fin;

   procedure Peer_Reset (S : Socket) is
   begin
      Sockets (S).Regs (3) := 0;
   end Peer_Reset;

   procedure Peer_Data (S : Socket; Data : Keel.Bus.SPI.Byte_Array) is
      M : Socket_Model renames Sockets (S);
   begin
      for B of Data loop
         M.Rx (Natural (M.Rx_WR) mod Rx_Size (S)) := B;
         M.Rx_WR := M.Rx_WR + 1;
      end loop;
      M.Regs (2) := M.Regs (2) or 16#04#;
   end Peer_Data;

   procedure Peer_Datagram
     (S : Socket; From : Keel.Bus.SPI.Byte_Array; Port : Unsigned_16;
      Data : Keel.Bus.SPI.Byte_Array) is
   begin
      Peer_Data (S, From & [Byte (Shift_Right (Port, 8)), Byte (Port and 255),
                            Byte (Data'Length / 256), Byte (Data'Length mod 256)]
                 & Data);
   end Peer_Datagram;

   function Wire_Take (S : Socket) return Keel.Bus.SPI.Byte_Array is
      R : constant Keel.Bus.SPI.Byte_Array :=
        Sockets (S).Wire (0 .. Sockets (S).Wired - 1);
   begin
      Sockets (S).Wired := 0;
      return R;
   end Wire_Take;

   procedure Set_Pointers (S : Socket; P : Unsigned_16) is
   begin
      Sockets (S).Tx_RD := P;
      Sockets (S).Rx_WR := P;
      Put16 (Sockets (S).Regs, 16#24#, P);
      Put16 (Sockets (S).Regs, 16#28#, P);
   end Set_Pointers;
begin
   Power_On;
end W5500_Model;
