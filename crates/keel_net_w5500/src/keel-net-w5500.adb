--  SPDX-License-Identifier: Apache-2.0
with Keel.Device;

package body Keel.Net.W5500 is
   use Interfaces;
   use type Keel.Device.Status;
   package SPI renames Keel.Device.SPI_Bus;

   --  Common registers (datasheet section 3.1)
   MR       : constant Unsigned_16 := 16#0000#;
   GAR      : constant Unsigned_16 := 16#0001#;
   SUBR     : constant Unsigned_16 := 16#0005#;
   SHAR     : constant Unsigned_16 := 16#0009#;
   SIPR     : constant Unsigned_16 := 16#000F#;
   PHYCFGR  : constant Unsigned_16 := 16#002E#;
   VERSIONR : constant Unsigned_16 := 16#0039#;
   --  Socket registers (section 3.2)
   Sn_MR    : constant Unsigned_16 := 16#0000#;
   Sn_CR    : constant Unsigned_16 := 16#0001#;
   Sn_IR    : constant Unsigned_16 := 16#0002#;
   Sn_SR    : constant Unsigned_16 := 16#0003#;
   Sn_PORT  : constant Unsigned_16 := 16#0004#;
   Sn_DIPR  : constant Unsigned_16 := 16#000C#;
   Sn_DPORT : constant Unsigned_16 := 16#0010#;
   Sn_RXBUF_SIZE : constant Unsigned_16 := 16#001E#;
   Sn_TXBUF_SIZE : constant Unsigned_16 := 16#001F#;
   Sn_TX_FSR : constant Unsigned_16 := 16#0020#;
   Sn_TX_WR : constant Unsigned_16 := 16#0024#;
   Sn_RX_RSR : constant Unsigned_16 := 16#0026#;
   Sn_RX_RD : constant Unsigned_16 := 16#0028#;
   --  Sn_MR protocols, Sn_CR commands, Sn_IR bits, Sn_SR states
   Mode_TCP : constant Byte := 16#01#;
   Mode_UDP : constant Byte := 16#02#;
   Cmd_Open    : constant Byte := 16#01#;
   Cmd_Listen  : constant Byte := 16#02#;
   Cmd_Connect : constant Byte := 16#04#;
   Cmd_Discon  : constant Byte := 16#08#;
   Cmd_Close   : constant Byte := 16#10#;
   Cmd_Send    : constant Byte := 16#20#;
   Cmd_Recv    : constant Byte := 16#40#;
   IR_Discon  : constant Byte := 16#02#;
   IR_Timeout : constant Byte := 16#08#;
   IR_Send_Ok : constant Byte := 16#10#;
   Sock_Closed      : constant Byte := 16#00#;
   Sock_Init        : constant Byte := 16#13#;
   Sock_Listen      : constant Byte := 16#14#;
   Sock_Syn_Sent    : constant Byte := 16#15#;
   Sock_Syn_Recv    : constant Byte := 16#16#;
   Sock_Established : constant Byte := 16#17#;
   Sock_Close_Wait  : constant Byte := 16#1C#;
   Sock_UDP         : constant Byte := 16#22#;

   --  How many times to read Sn_CR, MR or a 16-bit register before
   --  giving up: the datasheet gives no time, only that the chip
   --  clears them itself (Sn_CR, MR.RST)
   Tries : constant := 100;
   --  Data bytes per frame when the chip select cannot be held
   Piece : constant := 256;

   function Number (Slot : Valid_Slot) return Socket_Number is
     (Socket_Number (Slot) - 1);

   --  One frame: Address in Area, writing Data
   procedure Write_Frame
     (N : in out W5500_Handle; Area : Block; Socket : Socket_Number;
      Address : Unsigned_16; Data : Byte_Array; Stat : out Net_Status)
   is
      Head : Byte_Array (0 .. Header_Size - 1) := [others => 0];
      S, R : Keel.Device.Status;
      Done : Natural := 0;
   begin
      N.Bus.Acquire (S);
      if S = Keel.Device.Ok then
         Put_Header (Head, Address, Control (Area, Socket, True));
         N.Bus.Write (SPI.Byte_Array (Head), S);
         if S = Keel.Device.Ok and then Data'Length > 0 then
            N.Bus.Write (SPI.Byte_Array (Data), S);
         end if;
         N.Bus.Release (R);
         Stat := To_Net_Status (S);
         return;
      end if;
      --  No hold: header and data copied into one transfer
      loop
         declare
            Count : constant Natural := Natural'Min (Piece, Data'Length - Done);
            Frame : Byte_Array (0 .. Header_Size + Count - 1);
         begin
            Put_Header (Frame, Advance (Address, Done),
                        Control (Area, Socket, True));
            Frame (Header_Size .. Frame'Last) :=
              Data (Data'First + Done .. Data'First + Done + Count - 1);
            N.Bus.Write (SPI.Byte_Array (Frame), S);
            Stat := To_Net_Status (S);
            Done := Done + Count;
            exit when Stat /= Ok or else Done >= Data'Length;
         end;
      end loop;
   end Write_Frame;

   procedure Read_Frame
     (N : in out W5500_Handle; Area : Block; Socket : Socket_Number;
      Address : Unsigned_16; Data : out Byte_Array; Stat : out Net_Status)
   is
      Head : Byte_Array (0 .. Header_Size - 1) := [others => 0];
      S, R : Keel.Device.Status;
      Done : Natural := 0;
   begin
      Data := [others => 0];
      N.Bus.Acquire (S);
      if S = Keel.Device.Ok then
         Put_Header (Head, Address, Control (Area, Socket, False));
         N.Bus.Write (SPI.Byte_Array (Head), S);
         if S = Keel.Device.Ok and then Data'Length > 0 then
            N.Bus.Read (SPI.Byte_Array (Data), S);
         end if;
         N.Bus.Release (R);
         Stat := To_Net_Status (S);
         return;
      end if;
      loop
         declare
            Count : constant Natural := Natural'Min (Piece, Data'Length - Done);
            Out_Frame : Byte_Array (0 .. Header_Size + Count - 1) :=
              [others => 0];
            In_Frame : Byte_Array (0 .. Header_Size + Count - 1);
         begin
            Put_Header (Out_Frame, Advance (Address, Done),
                        Control (Area, Socket, False));
            N.Bus.Transfer (SPI.Byte_Array (Out_Frame),
                            SPI.Byte_Array (In_Frame), S);
            Stat := To_Net_Status (S);
            if Stat = Ok then
               Data (Data'First + Done .. Data'First + Done + Count - 1) :=
                 In_Frame (Header_Size .. In_Frame'Last);
            end if;
            Done := Done + Count;
            exit when Stat /= Ok or else Done >= Data'Length;
         end;
      end loop;
   end Read_Frame;

   procedure Write_8
     (N : in out W5500_Handle; Area : Block; Socket : Socket_Number;
      Address : Unsigned_16; Value : Byte; Stat : out Net_Status) is
   begin
      Write_Frame (N, Area, Socket, Address, [0 => Value], Stat);
   end Write_8;

   procedure Read_8
     (N : in out W5500_Handle; Area : Block; Socket : Socket_Number;
      Address : Unsigned_16; Value : out Byte; Stat : out Net_Status)
   is
      D : Byte_Array (0 .. 0);
   begin
      Read_Frame (N, Area, Socket, Address, D, Stat);
      Value := D (0);
   end Read_8;

   procedure Write_16
     (N : in out W5500_Handle; Socket : Socket_Number;
      Address : Unsigned_16; Value : Unsigned_16; Stat : out Net_Status) is
   begin
      Write_Frame (N, Socket_Registers, Socket, Address,
                   [Byte (Shift_Right (Value, 8)), Byte (Value and 16#FF#)],
                   Stat);
   end Write_16;

   --  A 16-bit socket register the chip may change while it is read:
   --  read until two readings agree (Sn_TX_FSR, Sn_RX_RSR)
   procedure Read_16
     (N : in out W5500_Handle; Socket : Socket_Number;
      Address : Unsigned_16; Value : out Unsigned_16; Stat : out Net_Status)
   is
      D : Byte_Array (0 .. 1);
      Last : Unsigned_16 := 0;
   begin
      Value := 0;
      for Try in 1 .. Tries loop
         Read_Frame (N, Socket_Registers, Socket, Address, D, Stat);
         if Stat /= Ok then
            return;
         end if;
         Value := U16_Of (D (0), D (1));
         if Try > 1 and then Value = Last then
            return;
         end if;
         Last := Value;
      end loop;
      Stat := Io_Error;
   end Read_16;

   --  Give socket n a command and wait for the chip to take it
   procedure Command
     (N : in out W5500_Handle; Socket : Socket_Number; Cmd : Byte;
      Stat : out Net_Status)
   is
      V : Byte;
   begin
      Write_8 (N, Socket_Registers, Socket, Sn_CR, Cmd, Stat);
      if Stat /= Ok then
         return;
      end if;
      for Try in 1 .. Tries loop
         Read_8 (N, Socket_Registers, Socket, Sn_CR, V, Stat);
         if Stat /= Ok or else V = 0 then
            return;
         end if;
      end loop;
      Stat := Io_Error;
   end Command;

   ----------------------------------------------------------------

   procedure Set_Hardware_Address
     (N : in out W5500_Handle; MAC : MAC_Address; Stat : out Net_Status) is
   begin
      if Is_Open (N) then
         Stat := In_Use;
      else
         N.MAC := MAC;
         Stat := Ok;
      end if;
   end Set_Hardware_Address;

   procedure Set_Buffer_Split
     (N : in out W5500_Handle; Rx, Tx : Split; Stat : out Net_Status) is
   begin
      if Is_Open (N) then
         Stat := In_Use;
      elsif not Valid_Split (Rx) or else not Valid_Split (Tx) then
         Stat := Invalid_Config;
      else
         N.Rx_Split := Rx;
         N.Tx_Split := Tx;
         Stat := Ok;
      end if;
   end Set_Buffer_Split;

   function Address_Bytes (A : IPv4_Address) return Byte_Array is
     [A (1), A (2), A (3), A (4)];

   procedure Read_Link (N : in out W5500_Handle; Stat : out Net_Status) is
      V : Byte;
   begin
      Read_8 (N, Common, 0, PHYCFGR, V, Stat);
      if Stat = Ok then
         if (V and 1) /= 0 then              --  LNK
            Set_Link_State (N, Address_Ready, Settings_Of (N).Address);
         else
            Set_Link_State (N, Link_Down, Any_Address);
         end if;
      end if;
   end Read_Link;

   overriding procedure Open
     (N : in out W5500_Handle; Config : Settings; Stat : out Net_Status)
   is
      V : Byte;
   begin
      if Is_Open (N) then
         Stat := In_Use;
         return;
      elsif Config.Mode = DHCP then
         Stat := Not_Supported;
         return;
      elsif N.MAC = [1 .. 6 => 0] then
         Stat := Invalid_Config;
         return;
      elsif not SPI.Is_Open (N.Bus.all) then
         Stat := Not_Open;
         return;
      end if;
      --  Software reset; MR.RST clears itself when done
      Write_8 (N, Common, 0, MR, 16#80#, Stat);
      if Stat /= Ok then
         return;
      end if;
      for Try in 1 .. Tries loop
         Read_8 (N, Common, 0, MR, V, Stat);
         exit when Stat /= Ok or else (V and 16#80#) = 0;
         if Try = Tries then
            Stat := Io_Error;
         end if;
      end loop;
      if Stat /= Ok then
         return;
      end if;
      Read_8 (N, Common, 0, VERSIONR, V, Stat);
      if Stat /= Ok then
         return;
      elsif V /= 16#04# then
         Stat := Io_Error;
         return;
      end if;
      Write_Frame (N, Common, 0, GAR, Address_Bytes (Config.Gateway), Stat);
      if Stat = Ok then
         Write_Frame (N, Common, 0, SUBR, Address_Bytes (Config.Netmask),
                      Stat);
      end if;
      if Stat = Ok then
         Write_Frame (N, Common, 0, SHAR, Byte_Array (N.MAC), Stat);
      end if;
      if Stat = Ok then
         Write_Frame (N, Common, 0, SIPR, Address_Bytes (Config.Address),
                      Stat);
      end if;
      for S in Socket_Number loop
         exit when Stat /= Ok;
         Write_8 (N, Socket_Registers, S, Sn_RXBUF_SIZE,
                  Byte (N.Rx_Split (S)), Stat);
         if Stat = Ok then
            Write_8 (N, Socket_Registers, S, Sn_TXBUF_SIZE,
                     Byte (N.Tx_Split (S)), Stat);
         end if;
      end loop;
      if Stat /= Ok then
         return;
      end if;
      N.Sockets := [others => <>];
      Mark_Open (N, Config);
      Read_Link (N, Stat);
   end Open;

   overriding procedure Close
     (N : in out W5500_Handle; Stat : out Net_Status)
   is
      Ignored : Net_Status;
   begin
      if not Is_Open (N) then
         Stat := Not_Open;
         return;
      end if;
      for S in Socket_Number loop
         if N.Sockets (S).Used then
            Command (N, S, Cmd_Close, Ignored);
         end if;
      end loop;
      N.Sockets := [others => <>];
      Mark_Closed (N);
      Stat := Ok;
   end Close;

   overriding procedure Poll
     (N : in out W5500_Handle; Now : Keel.Time.Time; Stat : out Net_Status)
   is
      pragma Unreferenced (Now);
   begin
      if not Is_Open (N) then
         Stat := Not_Open;
         return;
      end if;
      Read_Link (N, Stat);
      if Stat = Ok then
         Service (N);
      end if;
   end Poll;

   overriding procedure Acquire_Slot
     (B : in out W5500_Handle; Kind : Transport;
      Slot : out Socket_Slot; Stat : out Net_Status) is
   begin
      for S in Socket_Number loop
         --  A socket with no buffer cannot carry anything
         if not B.Sockets (S).Used and then B.Rx_Split (S) > 0
           and then B.Tx_Split (S) > 0
         then
            B.Sockets (S) := (Used => True, Kind => Kind, others => <>);
            Slot := Socket_Slot (S + 1);
            Stat := Ok;
            return;
         end if;
      end loop;
      Slot := No_Slot;
      Stat := No_Resources;
   end Acquire_Slot;

   overriding procedure Release_Slot
     (B : in out W5500_Handle; Slot : Valid_Slot; Stat : out Net_Status) is
   begin
      Command (B, Number (Slot), Cmd_Close, Stat);
      B.Sockets (Number (Slot)) := (others => <>);
   end Release_Slot;

   --  Sn_MR, Sn_PORT, OPEN, and the state OPEN must give
   procedure Open_Socket
     (B : in out W5500_Handle; S : Socket_Number; Mode : Byte;
      Port : Port_Number; Want : Byte; Stat : out Net_Status)
   is
      V : Byte;
   begin
      Write_8 (B, Socket_Registers, S, Sn_MR, Mode, Stat);
      if Stat = Ok then
         Write_16 (B, S, Sn_PORT, Unsigned_16 (Port), Stat);
      end if;
      if Stat = Ok then
         Command (B, S, Cmd_Open, Stat);
      end if;
      if Stat = Ok then
         Read_8 (B, Socket_Registers, S, Sn_SR, V, Stat);
         if Stat = Ok and then V /= Want then
            Stat := Io_Error;
         end if;
      end if;
   end Open_Socket;

   overriding procedure Start_Connect
     (B : in out W5500_Handle; Slot : Valid_Slot;
      To : IPv4_Address; Port : Port_Number; Stat : out Net_Status)
   is
      S : constant Socket_Number := Number (Slot);
      Local : constant Port_Number := Port_Number (B.Next_Port);
   begin
      B.Next_Port := (if B.Next_Port = Unsigned_16'Last
                      then First_Dynamic_Port else B.Next_Port + 1);
      Open_Socket (B, S, Mode_TCP, Local, Sock_Init, Stat);
      if Stat = Ok then
         Write_Frame (B, Socket_Registers, S, Sn_DIPR, Address_Bytes (To),
                      Stat);
      end if;
      if Stat = Ok then
         Write_16 (B, S, Sn_DPORT, Unsigned_16 (Port), Stat);
      end if;
      if Stat = Ok then
         Command (B, S, Cmd_Connect, Stat);
      end if;
      if Stat = Ok then
         B.Sockets (S).Step := Connecting;
      end if;
   end Start_Connect;

   overriding procedure Start_Listen
     (B : in out W5500_Handle; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status)
   is
      S : constant Socket_Number := Number (Slot);
   begin
      Open_Socket (B, S, Mode_TCP, Port, Sock_Init, Stat);
      if Stat = Ok then
         Command (B, S, Cmd_Listen, Stat);
      end if;
      if Stat = Ok then
         B.Sockets (S).Step := Listening;
      end if;
   end Start_Listen;

   overriding procedure Bind_UDP
     (B : in out W5500_Handle; Slot : Valid_Slot;
      Port : Port_Number; Stat : out Net_Status)
   is
      S : constant Socket_Number := Number (Slot);
   begin
      Open_Socket (B, S, Mode_UDP, Port, Sock_UDP, Stat);
      if Stat = Ok then
         B.Sockets (S).Step := Opened;
      end if;
   end Bind_UDP;

   overriding procedure Start_Close
     (B : in out W5500_Handle; Slot : Valid_Slot; Stat : out Net_Status)
   is
      S : constant Socket_Number := Number (Slot);
   begin
      if B.Sockets (S).Kind = TCP and then B.Sockets (S).Step = Connected then
         Command (B, S, Cmd_Discon, Stat);       --  FIN, an orderly close
      else
         Command (B, S, Cmd_Close, Stat);
      end if;
      B.Sockets (S).Step := Closing_Here;
   end Start_Close;

   overriding procedure Slot_State
     (B : in out W5500_Handle; Slot : Valid_Slot;
      State : out Socket_State; Reason : out Net_Status)
   is
      S : constant Socket_Number := Number (Slot);
      Info : Socket_Info renames B.Sockets (S);
      SR, IR : Byte;
      Left : Unsigned_16;
      St : Net_Status;
   begin
      Reason := Ok;
      Read_8 (B, Socket_Registers, S, Sn_SR, SR, St);
      if St = Ok then
         Read_8 (B, Socket_Registers, S, Sn_IR, IR, St);
      end if;
      if St /= Ok then
         State := Failed;
         Reason := St;
         return;
      end if;
      if IR /= 0 then
         Write_8 (B, Socket_Registers, S, Sn_IR, IR, St);   --  clear them
         if (IR and (IR_Send_Ok or IR_Timeout)) /= 0 then
            Info.Send_Busy := False;
         end if;
      end if;
      case SR is
         when Sock_Established =>
            Info.Step := Connected;
            State := Connected;
         when Sock_Close_Wait =>
            --  The peer sent FIN: closed once its last bytes are read
            Read_16 (B, S, Sn_RX_RSR, Left, St);
            State := (if St = Ok and then Left = 0 then Closed else Connected);
         when Sock_UDP =>
            State := Connected;
         when Sock_Init =>
            State := Opening;
         when Sock_Listen =>
            State := Listening;
         when Sock_Syn_Sent | Sock_Syn_Recv =>
            State := Connecting;
         when Sock_Closed =>
            case Info.Step is
               when Connecting | Listening =>
                  --  ARP or TCP timeout, or a RST (Sn_CR CONNECT)
                  State := Failed;
                  Reason := (if (IR and IR_Timeout) /= 0 then Timeout
                             else Connection_Refused);
               when Connected =>
                  if (IR and IR_Discon) /= 0 then
                     State := Closed;
                  else
                     State := Failed;
                     Reason := (if (IR and IR_Timeout) /= 0 then Timeout
                                else Connection_Reset);
                  end if;
               when others =>
                  State := Closed;
            end case;
            if State = Failed then
               Info.Step := Idle;
            end if;
         when others =>
            --  FIN_WAIT, CLOSING, TIME_WAIT, LAST_ACK
            State := Closing;
      end case;
   end Slot_State;

   overriding procedure Pull
     (B : in out W5500_Handle; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural; Stat : out Net_Status)
   is
      S : constant Socket_Number := Number (Slot);
      Size, Pointer : Unsigned_16;
      D : Byte_Array (0 .. 1);
   begin
      Into := [others => 0];
      Got := 0;
      Read_16 (B, S, Sn_RX_RSR, Size, Stat);
      if Stat /= Ok or else Size = 0 or else Into'Length = 0 then
         return;
      end if;
      Got := Natural'Min (Natural (Size), Into'Length);
      Read_Frame (B, Socket_Registers, S, Sn_RX_RD, D, Stat);
      if Stat /= Ok then
         Got := 0;
         return;
      end if;
      Pointer := U16_Of (D (0), D (1));
      Read_Frame (B, Socket_Rx_Buffer, S, Pointer,
                  Into (Into'First .. Into'First + Got - 1), Stat);
      if Stat = Ok then
         Write_16 (B, S, Sn_RX_RD, Advance (Pointer, Got), Stat);
      end if;
      if Stat = Ok then
         Command (B, S, Cmd_Recv, Stat);
      end if;
      if Stat /= Ok then
         Got := 0;
      end if;
   end Pull;

   --  Queue Data at Sn_TX_WR and SEND it
   procedure Send_Data
     (B : in out W5500_Handle; S : Socket_Number; Data : Byte_Array;
      Stat : out Net_Status)
   is
      D : Byte_Array (0 .. 1);
      Pointer : Unsigned_16;
   begin
      Read_Frame (B, Socket_Registers, S, Sn_TX_WR, D, Stat);
      if Stat /= Ok then
         return;
      end if;
      Pointer := U16_Of (D (0), D (1));
      Write_Frame (B, Socket_Tx_Buffer, S, Pointer, Data, Stat);
      if Stat = Ok then
         Write_16 (B, S, Sn_TX_WR, Advance (Pointer, Data'Length), Stat);
      end if;
      if Stat = Ok then
         Command (B, S, Cmd_Send, Stat);
      end if;
      if Stat = Ok then
         B.Sockets (S).Send_Busy := True;
      end if;
   end Send_Data;

   overriding procedure Push
     (B : in out W5500_Handle; Slot : Valid_Slot;
      From : Byte_Array; Sent : out Natural; Stat : out Net_Status)
   is
      S : constant Socket_Number := Number (Slot);
      Free : Unsigned_16;
   begin
      Sent := 0;
      if B.Sockets (S).Step /= Connected then
         Stat := Not_Connected;
         return;
      end if;
      --  One SEND at a time: wait for SEND_OK (Sn_IR) first
      Stat := Ok;
      if B.Sockets (S).Send_Busy or else From'Length = 0 then
         return;
      end if;
      Read_16 (B, S, Sn_TX_FSR, Free, Stat);
      if Stat /= Ok or else Free = 0 then
         return;
      end if;
      Sent := Natural'Min (Natural (Free), From'Length);
      Send_Data (B, S, From (From'First .. From'First + Sent - 1), Stat);
      if Stat /= Ok then
         Sent := 0;
      end if;
   end Push;

   overriding procedure Pending_Datagram
     (B : in out W5500_Handle; Slot : Valid_Slot; Size : out Natural)
   is
      S : constant Socket_Number := Number (Slot);
      Left : Unsigned_16;
      D : Byte_Array (0 .. 1);
      H : Byte_Array (0 .. UDP_Header_Size - 1);
      From : IPv4_Address;
      Port : Port_Number;
      St : Net_Status;
   begin
      Size := 0;
      Read_16 (B, S, Sn_RX_RSR, Left, St);
      if St /= Ok or else Natural (Left) < UDP_Header_Size then
         return;
      end if;
      Read_Frame (B, Socket_Registers, S, Sn_RX_RD, D, St);
      if St = Ok then
         Read_Frame (B, Socket_Rx_Buffer, S, U16_Of (D (0), D (1)), H, St);
      end if;
      if St = Ok then
         Parse_UDP_Header (H, From, Port, Size);
      end if;
   end Pending_Datagram;

   overriding procedure Pull_Datagram
     (B : in out W5500_Handle; Slot : Valid_Slot;
      Into : out Byte_Array; Got : out Natural;
      From : out IPv4_Address; Port : out Port_Number;
      Stat : out Net_Status)
   is
      S : constant Socket_Number := Number (Slot);
      Left, Pointer : Unsigned_16;
      D : Byte_Array (0 .. 1);
      H : Byte_Array (0 .. UDP_Header_Size - 1);
      Size : Natural;
   begin
      Into := [others => 0];
      Got := 0;
      From := Any_Address;
      Port := 0;
      Read_16 (B, S, Sn_RX_RSR, Left, Stat);
      if Stat /= Ok then
         return;
      elsif Natural (Left) < UDP_Header_Size then
         Stat := Would_Block;
         return;
      end if;
      Read_Frame (B, Socket_Registers, S, Sn_RX_RD, D, Stat);
      if Stat /= Ok then
         return;
      end if;
      Pointer := U16_Of (D (0), D (1));
      Read_Frame (B, Socket_Rx_Buffer, S, Pointer, H, Stat);
      if Stat /= Ok then
         return;
      end if;
      Parse_UDP_Header (H, From, Port, Size);
      Got := Natural'Min (Size, Into'Length);
      if Got > 0 then
         Read_Frame (B, Socket_Rx_Buffer, S,
                     Advance (Pointer, UDP_Header_Size),
                     Into (Into'First .. Into'First + Got - 1), Stat);
      end if;
      --  The whole datagram goes, whatever did not fit too
      if Stat = Ok then
         Write_16 (B, S, Sn_RX_RD,
                   Advance (Pointer, UDP_Header_Size + Size), Stat);
      end if;
      if Stat = Ok then
         Command (B, S, Cmd_Recv, Stat);
      end if;
      if Stat /= Ok then
         Got := 0;
      end if;
   end Pull_Datagram;

   overriding procedure Push_Datagram
     (B : in out W5500_Handle; Slot : Valid_Slot;
      Data : Byte_Array; To : IPv4_Address; Port : Port_Number;
      Stat : out Net_Status)
   is
      S : constant Socket_Number := Number (Slot);
      Free : Unsigned_16;
   begin
      if Data'Length > Bytes_Of (B.Tx_Split (S)) then
         Stat := Protocol_Error;
         return;
      elsif B.Sockets (S).Send_Busy then
         Stat := Would_Block;
         return;
      end if;
      Read_16 (B, S, Sn_TX_FSR, Free, Stat);
      if Stat /= Ok then
         return;
      elsif Natural (Free) < Data'Length then
         Stat := Would_Block;
         return;
      end if;
      Write_Frame (B, Socket_Registers, S, Sn_DIPR, Address_Bytes (To), Stat);
      if Stat = Ok then
         Write_16 (B, S, Sn_DPORT, Unsigned_16 (Port), Stat);
      end if;
      if Stat = Ok then
         Send_Data (B, S, Data, Stat);
      end if;
   end Push_Datagram;
end Keel.Net.W5500;
