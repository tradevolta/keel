--  SPDX-License-Identifier: Apache-2.0
with Keel.UI.Canvas;

generic
   with package Screen is new Keel.UI.Canvas (<>);
package Pipeline_Scene.Painter is
   procedure Paint (C : in out Screen.Canvas; R : Readings)
     with Pre => Screen.Ours (C);
end Pipeline_Scene.Painter;
