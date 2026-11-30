--  SPDX-License-Identifier: Apache-2.0
--  The screen, as the filter's job sees it: start it, show a frame.
--  The Pico's body is Chapter 16's display with this chapter's
--  scene; the NUCLEO's has no screen.
with Keel;           use Keel;
with Pipeline_Scene;

package Pipeline_Display is
   procedure Initialize (Stat : out Status);
   function Is_Ready return Boolean;
   function Name return String;

   --  Draw R and start sending it, as Chapter 16's Show does
   procedure Show (R : Pipeline_Scene.Readings)
     with Pre => Is_Ready;

   --  Frames sent, and the last one's drawing time
   function Frames return Natural;
   function Draw_Us return Natural;
end Pipeline_Display;
