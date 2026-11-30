--  SPDX-License-Identifier: Apache-2.0
--  This board has no screen in the pipeline: Chapter 16's display
--  is on the chip HAL, which the runtime's timer rules out here
package body Pipeline_Display is
   procedure Initialize (Stat : out Status) is
   begin
      Stat := Not_Supported;
   end Initialize;

   function Is_Ready return Boolean is (False);
   function Name return String is ("none");
   procedure Show (R : Pipeline_Scene.Readings) is null;
   function Frames return Natural is (0);
   function Draw_Us return Natural is (0);
end Pipeline_Display;
