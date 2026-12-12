package Keel.Bus.I2C.Fake.Script is
   Max_Steps : constant := 32;
   Max_Bytes : constant := 16;

   --  Forget the old script and answer at Addr
   procedure Attach (Addr : Device_Address);

   procedure Expect_Write (Data : Byte_Array)
     with Pre => Data'Length in 1 .. Max_Bytes;
   procedure Expect_Read (Reply : Byte_Array)
     with Pre => Reply'Length in 1 .. Max_Bytes;
   --  The next address phase gets no acknowledge
   procedure Expect_Nack;

   --  Every step taken, and nothing went wrong
   function Done return Boolean;
   --  Steps taken so far, and steps in the script
   function Taken return Natural;
   function Steps return Natural;
   --  The first difference, or "" if none
   function Problem return String;
end Keel.Bus.I2C.Fake.Script;
