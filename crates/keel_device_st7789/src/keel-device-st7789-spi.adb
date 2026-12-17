--  SPDX-License-Identifier: Apache-2.0
package body Keel.Device.ST7789.SPI
  with SPARK_Mode => Off
is
   No_Receipt : Keel.DMA.Receipt;

   procedure Set_Line
     (L : in out Lines.Output_Line'Class; To : Keel.GPIO.Level) is
   begin
      Lines.Set (L, To);
   end Set_Line;

   function From_Keel (K : Keel.Status) return Status is
     (case K is
        when Keel.Ok => Ok,
        when Keel.In_Use => In_Use,
        when Keel.Not_Supported => Not_Supported,
        when Keel.Timeout => Io_Error);

   --  Can the handle hold its chip select? Asks by holding it.
   procedure Check_Hold
     (S : Screen; Stat : out Status)
   is
      H : Keel.Device.Status;
   begin
      if not S.Device.Is_Open then
         Stat := Not_Open;
         return;
      end if;
      S.Device.Acquire (H);
      if H = Ok then
         S.Device.Release (H);
      end if;
      Stat := (if H = Ok then Ok else H);
   end Check_Hold;

   function To_Driver (W : Window) return Driver.Window is
     (X => W.X, Y => W.Y, Across => W.Across, Down => W.Down);

   procedure Open
     (S : in out Screen; T : Rotation := 0; Stat : out Status)
   is
      K : Keel.Status;
   begin
      Check_Hold (S, Stat);
      if Stat /= Ok then
         return;
      end if;
      Driver.Reset (S.RST.all);
      Driver.Initialize (S.Panel, S.Device.all, S.DC.all, Driver.Rotation (T), K);
      Stat := From_Keel (K);
   end Open;

   function Is_Open (S : Screen) return Boolean is
     (Driver.Ready (S.Panel));
   function Rotation_Of (S : Screen) return Rotation is
     (Rotation (Driver.Turn (S.Panel)));

   procedure Fill
     (S : in out Screen; W : Window; Ink : Pixel; Stat : out Status)
   is
      K : Keel.Status;
   begin
      if not Is_Open (S) then
         Stat := Not_Open;
      elsif Is_Streaming (S) then
         Stat := In_Use;
      else
         Driver.Fill (S.Panel, S.Device.all, S.DC.all, To_Driver (W), Ink, K);
         Stat := From_Keel (K);
      end if;
   end Fill;

   procedure Start_Window
     (S : in out Screen; W : Window; From : Keel.DMA.Region;
      Stat : out Status)
   is
      K : Keel.Status;
   begin
      if not Is_Open (S) then
         Stat := Not_Open;
      elsif Is_Streaming (S) then
         Stat := In_Use;
      elsif Keel.DMA.Is_Register (From)
        or else Keel.DMA.Length (From) < 2 * Pixels (W)
      then
         Stat := Invalid_Config;
      else
         Driver.Start_Window
           (S.Panel, S.Device.all, S.DC.all, To_Driver (W), From, K);
         Stat := From_Keel (K);
      end if;
   end Start_Window;

   procedure Finish_Window
     (S : in out Screen; Done : out Keel.DMA.Receipt;
      Stat : out Status) is
   begin
      if not Is_Streaming (S) then
         Done := No_Receipt;
         Stat := Invalid_Config;
         return;
      end if;
      Driver.Finish_Window (S.Panel, S.Device.all, Done);
      Stat := Ok;
   end Finish_Window;

   function Is_Streaming (S : Screen) return Boolean is
     (Driver.Streaming (S.Panel));
end Keel.Device.ST7789.SPI;
