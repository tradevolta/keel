--  SPDX-License-Identifier: Apache-2.0
package body Keel.IO
  with SPARK_Mode => Off
is
   procedure Open
     (C      : aliased in out Controller'Class;
      Id     : Pin_Id;
      Config : Line_Config;
      L      : out Line;
      Stat   : out Keel.Status)
   is
      S : Keel.Status;
   begin
      L.C := null;
      L.Id := 0;
      L.Kind := Config.Kind;
      if Id >= C.Pin_Count then
         Stat := Keel.Invalid_Config;
         return;
      end if;

      C.Open_Pin (Id, Config, S);
      if S /= Keel.Ok then
         Stat := S;
         return;
      end if;

      L.C := C'Unchecked_Access;
      L.Id := Id;
      L.Kind := Config.Kind;
      Stat := Keel.Ok;
   end Open;

   procedure Close
     (L    : in out Line;
      Stat : out Keel.Status)
   is
      S : Keel.Status;
   begin
      if L.C = null then
         Stat := Keel.Not_Open;
         return;
      end if;

      L.C.Close_Pin (L.Id, S);
      if S = Keel.Ok then
         L.C := null;
         L.Id := 0;
      end if;
      Stat := S;
   end Close;

   procedure Write
     (L    : in out Line;
      To   : Keel.GPIO.Level;
      Stat : out Keel.Status)
   is
      S : Keel.Status;
   begin
      if L.C = null then
         Stat := Keel.Not_Open;
      elsif L.Kind /= Output then
         Stat := Keel.Not_Supported;
      else
         L.C.Write (L.Id, To, S);
         Stat := S;
      end if;
   end Write;

   procedure Read
     (L     : in out Line;
      Value : out Keel.GPIO.Level;
      Stat  : out Keel.Status)
   is
      S : Keel.Status;
   begin
      Value := Keel.GPIO.Low;
      if L.C = null then
         Stat := Keel.Not_Open;
      elsif L.Kind /= Input then
         Stat := Keel.Not_Supported;
      else
         L.C.Read (L.Id, Value, S);
         Stat := S;
      end if;
   end Read;

   procedure Watch
     (L    : in out Line;
      On   : Edge_Set;
      Stat : out Keel.Status)
   is
      S : Keel.Status;
   begin
      if L.C = null then
         Stat := Keel.Not_Open;
      elsif L.Kind /= Input then
         Stat := Keel.Not_Supported;
      else
         L.C.Watch (L.Id, On, S);
         Stat := S;
      end if;
   end Watch;

   procedure Pending
     (L     : in out Line;
      Edges : out Edge_Set;
      Stat  : out Keel.Status)
   is
      S : Keel.Status;
   begin
      Edges := No_Edges;
      if L.C = null then
         Stat := Keel.Not_Open;
      elsif L.Kind /= Input then
         Stat := Keel.Not_Supported;
      else
         L.C.Pending (L.Id, Edges, S);
         Stat := S;
      end if;
   end Pending;

   procedure Acknowledge
     (L    : in out Line;
      On   : Edge_Set;
      Stat : out Keel.Status)
   is
      S : Keel.Status;
   begin
      if L.C = null then
         Stat := Keel.Not_Open;
      elsif L.Kind /= Input then
         Stat := Keel.Not_Supported;
      else
         L.C.Acknowledge (L.Id, On, S);
         Stat := S;
      end if;
   end Acknowledge;

   function Is_Open (L : Line) return Boolean is
     (L.C /= null);

   function Kind_Of (L : Line) return Line_Kind is
     (L.Kind);

   function Id_Of (L : Line) return Pin_Id is
     (L.Id);
end Keel.IO;
