generic
   type Device (<>) is limited private;
   with procedure Read
     (D : in out Device; N : Block_Number; Data : out Block;
      Stat : out Status);
   with procedure Write
     (D : in out Device; N : Block_Number; Data : Block;
      Stat : out Status);
   with function Blocks (D : Device) return Block_Number;
package Keel.FS.Block_Device
  with Pure, SPARK_Mode
is
   pragma Warnings (Off, Read);
   pragma Warnings (Off, Write);
   pragma Warnings (Off, Blocks);
end Keel.FS.Block_Device;
