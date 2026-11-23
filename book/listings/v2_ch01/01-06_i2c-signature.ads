--  What a device driver needs from a bus. Write sends Data to To.
--  Read fills Data from From. Write_Read sends Command, then a
--  repeated START, then reads Data, with no STOP between: a
--  register read. Each starts with a START and ends with a STOP,
--  and Data and Command hold 1 to 255 bytes.
Max_Transfer : constant := 255;

generic
   type Controller (<>) is limited private;
   with procedure Write
     (Bus  : in out Controller;
      To   : Device_Address;
      Data : Byte_Array;
      Stat : out Status);
   with procedure Read
     (Bus  : in out Controller;
      From : Device_Address;
      Data : out Byte_Array;
      Stat : out Status);
   with procedure Write_Read
     (Bus     : in out Controller;
      To      : Device_Address;
      Command : Byte_Array;
      Data    : out Byte_Array;
      Stat    : out Status);
package Controller_Signature is
   pragma Warnings (Off, Write);
   pragma Warnings (Off, Read);
   pragma Warnings (Off, Write_Read);
end Controller_Signature;
