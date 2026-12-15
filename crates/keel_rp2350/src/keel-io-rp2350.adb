--  SPDX-License-Identifier: Apache-2.0
package body Keel.IO.RP2350
  with SPARK_Mode => Off
is
   use Keel.GPIO;
   use Keel.GPIO.RP2350;

   procedure Initialize (C : out Controller) is
   begin
      C.Ready := False;
      C.Slots := [others => Closed];
      Enable;
      C.Ready := True;
   end Initialize;

   function Initialized (C : Controller) return Boolean is
     (C.Ready);

   function Pin_Count (C : Controller) return Natural is
      pragma Unreferenced (C);
   begin
      return 30;
   end Pin_Count;

   function Supports
     (C   : Controller;
      Id  : Keel.IO.Pin_Id;
      Cap : Keel.IO.Capability) return Boolean
   is
      pragma Unreferenced (C);
   begin
      if Id > 29 then
         return False;
      end if;

      case Cap is
         when Keel.IO.Input
            | Keel.IO.Output
            | Keel.IO.Pull_Up
            | Keel.IO.Pull_Down
            | Keel.IO.Edge_Interrupt =>
            return True;
         when Keel.IO.Open_Drain
            | Keel.IO.Analog
            | Keel.IO.PWM =>
            return False;
      end case;
   end Supports;

   procedure Open_Pin
     (C      : in out Controller;
      Id     : Keel.IO.Pin_Id;
      Config : Keel.IO.Line_Config;
      Stat   : out Keel.Status)
   is
      S : Keel.Status;
      P : Rp_Pin;
   begin
      if not C.Ready then
         Stat := Keel.Io_Error;
         return;
      end if;
      if Id > 29 then
         Stat := Keel.Not_Supported;
         return;
      end if;

      P := Rp_Pin (Id);
      if C.Slots (P) /= Closed then
         Stat := Keel.In_Use;
         return;
      end if;

      case Config.Kind is
         when Keel.IO.Input =>
            if Is_Claimed (Inputs (P).all) then
               Stat := Keel.In_Use;
               return;
            end if;
            Claim (Inputs (P).all, (Bias => Config.Bias), S);
            if S = Keel.Ok then
               C.Slots (P) := Input_Open;
            end if;
            Stat := S;

         when Keel.IO.Output =>
            if Config.Open_Drain then
               Stat := Keel.Not_Supported;
               return;
            end if;
            if Is_Claimed (Outputs (P).all) then
               Stat := Keel.In_Use;
               return;
            end if;
            Claim
              (Outputs (P).all,
               (Initial => Config.Initial, Slew => Config.Slew),
               S);
            if S = Keel.Ok then
               C.Slots (P) := Output_Open;
            end if;
            Stat := S;
      end case;
   end Open_Pin;

   procedure Close_Pin
     (C    : in out Controller;
      Id   : Keel.IO.Pin_Id;
      Stat : out Keel.Status)
   is
      P : Rp_Pin;
   begin
      if not C.Ready then
         Stat := Keel.Io_Error;
         return;
      end if;
      if Id > 29 then
         Stat := Keel.Not_Supported;
         return;
      end if;

      P := Rp_Pin (Id);
      case C.Slots (P) is
         when Closed =>
            Stat := Keel.Not_Open;

         when Input_Open =>
            Release (Inputs (P).all);
            C.Slots (P) := Closed;
            Stat := Keel.Ok;

         when Output_Open =>
            Release (Outputs (P).all);
            C.Slots (P) := Closed;
            Stat := Keel.Ok;
      end case;
   end Close_Pin;

   procedure Write
     (C    : in out Controller;
      Id   : Keel.IO.Pin_Id;
      To   : Keel.GPIO.Level;
      Stat : out Keel.Status)
   is
      P : Rp_Pin;
   begin
      if not C.Ready then
         Stat := Keel.Io_Error;
         return;
      end if;
      if Id > 29 then
         Stat := Keel.Not_Supported;
         return;
      end if;

      P := Rp_Pin (Id);
      case C.Slots (P) is
         when Output_Open =>
            Set (Outputs (P).all, To);
            Stat := Keel.Ok;
         when Input_Open =>
            Stat := Keel.Not_Supported;
         when Closed =>
            Stat := Keel.Not_Open;
      end case;
   end Write;

   procedure Read
     (C     : in out Controller;
      Id    : Keel.IO.Pin_Id;
      Value : out Keel.GPIO.Level;
      Stat  : out Keel.Status)
   is
      P : Rp_Pin;
   begin
      Value := Keel.GPIO.Low;
      if not C.Ready then
         Stat := Keel.Io_Error;
         return;
      end if;
      if Id > 29 then
         Stat := Keel.Not_Supported;
         return;
      end if;

      P := Rp_Pin (Id);
      case C.Slots (P) is
         when Input_Open =>
            Value := Get (Inputs (P).all);
            Stat := Keel.Ok;
         when Output_Open =>
            Stat := Keel.Not_Supported;
         when Closed =>
            Stat := Keel.Not_Open;
      end case;
   end Read;

   procedure Watch
     (C    : in out Controller;
      Id   : Keel.IO.Pin_Id;
      On   : Keel.IO.Edge_Set;
      Stat : out Keel.Status)
   is
      P : Rp_Pin;
   begin
      if not C.Ready then
         Stat := Keel.Io_Error;
         return;
      end if;
      if Id > 29 then
         Stat := Keel.Not_Supported;
         return;
      end if;

      P := Rp_Pin (Id);
      if C.Slots (P) /= Input_Open then
         Stat := (if C.Slots (P) = Closed
                  then Keel.Not_Open else Keel.Not_Supported);
         return;
      end if;

      Watch
        (Inputs (P).all,
         (Falling => On (Keel.IO.Falling),
          Rising  => On (Keel.IO.Rising)));
      Stat := Keel.Ok;
   end Watch;

   procedure Pending
     (C     : in out Controller;
      Id    : Keel.IO.Pin_Id;
      Edges : out Keel.IO.Edge_Set;
      Stat  : out Keel.Status)
   is
      P : Rp_Pin;
      E : Keel.GPIO.RP2350.Edges;
   begin
      Edges := Keel.IO.No_Edges;
      if not C.Ready then
         Stat := Keel.Io_Error;
         return;
      end if;
      if Id > 29 then
         Stat := Keel.Not_Supported;
         return;
      end if;

      P := Rp_Pin (Id);
      if C.Slots (P) /= Input_Open then
         Stat := (if C.Slots (P) = Closed
                  then Keel.Not_Open else Keel.Not_Supported);
         return;
      end if;

      E := Seen (Inputs (P).all);
      Edges (Keel.IO.Falling) := E.Falling;
      Edges (Keel.IO.Rising) := E.Rising;
      Stat := Keel.Ok;
   end Pending;

   procedure Acknowledge
     (C    : in out Controller;
      Id   : Keel.IO.Pin_Id;
      On   : Keel.IO.Edge_Set;
      Stat : out Keel.Status)
   is
      P : Rp_Pin;
   begin
      if not C.Ready then
         Stat := Keel.Io_Error;
         return;
      end if;
      if Id > 29 then
         Stat := Keel.Not_Supported;
         return;
      end if;

      P := Rp_Pin (Id);
      if C.Slots (P) /= Input_Open then
         Stat := (if C.Slots (P) = Closed
                  then Keel.Not_Open else Keel.Not_Supported);
         return;
      end if;

      Acknowledge
        (Inputs (P).all,
         (Falling => On (Keel.IO.Falling),
          Rising  => On (Keel.IO.Rising)));
      Stat := Keel.Ok;
   end Acknowledge;

end Keel.IO.RP2350;
