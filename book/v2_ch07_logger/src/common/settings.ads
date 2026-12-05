--  SPDX-License-Identifier: Apache-2.0
--  The logger's settings, in the key/value store on the board's own
--  flash: the logging period and the boot count. Values are decimal
--  text, so that "kv" shows them as they are.
with Keel.FS;

package Settings is
   procedure Mount (Stat : out Keel.FS.Result);
   function Mounted return Boolean;

   --  Key's value, or Default if there is none or it isn't a number
   function Get (Key : String; Default : Natural) return Natural;
   procedure Put
     (Key : String; Value : Natural; Stat : out Keel.FS.Result);
   procedure Remove (Key : String; Stat : out Keel.FS.Result);

   --  Every key and value, one a line, on the console
   procedure Show;
   --  "104 of 4096 bytes used in sector 1, generation 3, ..."
   function Summary return String;
end Settings;
