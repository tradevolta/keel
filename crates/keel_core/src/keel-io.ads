--  SPDX-License-Identifier: Apache-2.0
--  Keel.IO: the runtime digital I/O contract above Keel.GPIO.
--
--  Keel.GPIO signatures are the zero-cost path for drivers: a generic
--  takes a pin type and calls Set or Get directly. This package adds the
--  runtime path a board needs when pins come from different providers:
--  on-chip GPIO, an I2C expander, a USB bridge, or a host fake.
--
--  A Controller is the provider. A Line is a borrowed, non-copyable
--  capability to one pin on one controller. The board opens lines;
--  drivers receive lines; neither needs to know which chip produced
--  them. The line does not own the controller and must not outlive it.
with Keel.GPIO;

package Keel.IO
  with Preelaborate, SPARK_Mode => Off
is
   subtype Pin_Id is Natural range 0 .. 255;

   type Line_Kind is (Input, Output);

   type Capability is
     (Input,
      Output,
      Open_Drain,
      Pull_Up,
      Pull_Down,
      Edge_Interrupt,
      Analog,
      PWM);

   type Capabilities is array (Capability) of Boolean;

   --  The complete electrical request for one line. A controller may
   --  reject any part of it with Not_Supported. Input and Output are
   --  the existing Keel.GPIO configuration records, so the portable
   --  layer does not invent a second electrical vocabulary.
   type Line_Config (Kind : Line_Kind) is record
      case Kind is
         when Input =>
            Bias : Keel.GPIO.Pull := Keel.GPIO.Pull_Up;
         when Output =>
            Initial    : Keel.GPIO.Level := Keel.GPIO.Low;
            Slew       : Keel.GPIO.Slew_Rate := Keel.GPIO.Slow;
            Open_Drain : Boolean := False;
      end case;
   end record;

   type Edge is (Rising, Falling);
   type Edge_Set is array (Edge) of Boolean;

   No_Edges : constant Edge_Set := [others => False];
   Both_Edges : constant Edge_Set := [others => True];

   --  The provider contract. Implementations own the hardware registers
   --  or the remote expander transaction; they do not own the board or
   --  the application's line handles.
   type Controller is limited interface;

   function Pin_Count (C : Controller) return Natural is abstract;

   function Supports
     (C   : Controller;
      Id  : Pin_Id;
      Cap : Capability) return Boolean is abstract;

   procedure Open_Pin
     (C      : in out Controller;
      Id     : Pin_Id;
      Config : Line_Config;
      Stat   : out Keel.Status) is abstract;

   procedure Close_Pin
     (C    : in out Controller;
      Id   : Pin_Id;
      Stat : out Keel.Status) is abstract;

   procedure Write
     (C    : in out Controller;
      Id   : Pin_Id;
      To   : Keel.GPIO.Level;
      Stat : out Keel.Status) is abstract;

   procedure Read
     (C     : in out Controller;
      Id    : Pin_Id;
      Value : out Keel.GPIO.Level;
      Stat  : out Keel.Status) is abstract;

   procedure Watch
     (C    : in out Controller;
      Id   : Pin_Id;
      On   : Edge_Set;
      Stat : out Keel.Status) is abstract;

   procedure Pending
     (C     : in out Controller;
      Id    : Pin_Id;
      Edges : out Edge_Set;
      Stat  : out Keel.Status) is abstract;

   procedure Acknowledge
     (C    : in out Controller;
      Id   : Pin_Id;
      On   : Edge_Set;
      Stat : out Keel.Status) is abstract;

   type Controller_Ref is access all Controller'Class;

   --  A borrowed capability, not an owning smart pointer. It must not
   --  outlive its controller. The record is limited so it cannot be
   --  copied accidentally.
   type Line is limited private;

   function Is_Open (L : Line) return Boolean;

   procedure Open
     (C      : aliased in out Controller'Class;
      Id     : Pin_Id;
      Config : Line_Config;
      L      : out Line;
      Stat   : out Keel.Status)
     with Post => (if Stat = Keel.Ok then Is_Open (L));

   procedure Close
     (L    : in out Line;
      Stat : out Keel.Status);

   procedure Write
     (L    : in out Line;
      To   : Keel.GPIO.Level;
      Stat : out Keel.Status);

   procedure Read
     (L     : in out Line;
      Value : out Keel.GPIO.Level;
      Stat  : out Keel.Status);

   procedure Watch
     (L    : in out Line;
      On   : Edge_Set;
      Stat : out Keel.Status);

   procedure Pending
     (L     : in out Line;
      Edges : out Edge_Set;
      Stat  : out Keel.Status);

   procedure Acknowledge
     (L    : in out Line;
      On   : Edge_Set;
      Stat : out Keel.Status);

   function Kind_Of (L : Line) return Line_Kind;
   function Id_Of (L : Line) return Pin_Id;

private
   type Line is limited record
      C    : Controller_Ref := null;
      Id   : Pin_Id := 0;
      Kind : Line_Kind := Input;
   end record;
end Keel.IO;
