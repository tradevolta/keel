type Error_State is (Error_Active, Error_Passive, Bus_Off);

Passive_Level : constant := 128;
Off_Level     : constant := 256;
Warning_Level : constant := 96;

function State_Of (TEC, REC : Natural) return Error_State is
  (if TEC >= Off_Level then Bus_Off
   elsif TEC >= Passive_Level or else REC >= Passive_Level
   then Error_Passive
   else Error_Active);

--  What a controller reports. Its registers hold a TEC of 0 to
--  255, so bus-off comes from a flag of its own (the MCP2515's
--  EFLG.TXBO, the FDCAN's PSR.BO), and State is the controller's.
subtype Count_8 is Natural range 0 .. 255;
type Health is record
   State   : Error_State := Error_Active;
   TEC     : Count_8     := 0;
   REC     : Count_8     := 0;
   Warning : Boolean     := False;
end record;
