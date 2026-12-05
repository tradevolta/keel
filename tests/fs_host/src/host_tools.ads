--  SPDX-License-Identifier: Apache-2.0
--  The Linux tools the FAT tests check Keel's work with: mkfs.fat
--  and fsck.fat from dosfstools, mcopy from mtools
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package Host_Tools is
   --  The full path of a tool, from PATH or /usr/sbin or /sbin
   function Tool (Name : String) return String;

   --  The last tool's output, stdout and stderr
   Output : Unbounded_String;

   --  Run a tool with Args, its output through the file Log; the
   --  tool's exit status, or -1 if it couldn't start
   function Run (Name, Args, Log : String) return Integer;

   --  A whole file, byte for byte: Text_IO would add or drop a final
   --  line terminator
   function Text_Of (File_Path : String) return String;

   --  Put Line on standard output, broken at spaces into lines of 72
   --  columns at most, the later ones indented by two
   procedure Say (Line : String);
end Host_Tools;
