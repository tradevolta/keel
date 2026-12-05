--  SPDX-License-Identifier: Apache-2.0
--  Keel.FS.FAT: FAT16 and FAT32 on a block device, in the root
--  directory, with 8.3 names: enough for a logger's files, and no
--  heap. Writes go data first, then the FAT, then the directory, so a
--  power cut never leaves a file's size covering data not written.
with Interfaces; use Interfaces;
with Keel.FS.Block_Device;

generic
   with package Disk is new Keel.FS.Block_Device (<>);
   --  The time for a directory entry, from Keel.FS.Dates.Pack
   with function Now return Unsigned_32;
package Keel.FS.FAT is
   type Kind is (FAT16, FAT32);

   type Volume is limited private;
   function Is_Mounted (V : Volume) return Boolean;

   --  Find the volume, in block 0 or in the first partition the
   --  master boot record lists, and check its boot sector
   procedure Mount
     (V : in out Volume; D : in out Disk.Device; Stat : out Result)
     with Post => Is_Mounted (V) = (Stat = Ok);

   function Format_Of (V : Volume) return Kind
     with Pre => Is_Mounted (V);
   function Cluster_Bytes (V : Volume) return Positive
     with Pre => Is_Mounted (V);
   function Clusters (V : Volume) return Unsigned_32
     with Pre => Is_Mounted (V);

   --  Count the free clusters: reads the whole FAT
   procedure Count_Free
     (V : in out Volume;
      D : in out Disk.Device;
      Free : out Unsigned_32;
      Stat : out Result)
     with Pre => Is_Mounted (V);

   type Mode is (Read, Append);
   type File is limited private;
   function Is_Open (F : File) return Boolean;
   function Size (F : File) return Unsigned_32;

   --  Open Name, an 8.3 name such as "26120410.CSV", in the root
   --  directory. Append creates the file if there is none.
   procedure Open
     (V : in out Volume;
      D : in out Disk.Device;
      F : in out File;
      Name : String;
      How : Mode;
      Stat : out Result)
     with Pre => Is_Mounted (V) and then not Is_Open (F),
          Post => Is_Open (F) = (Stat = Ok);

   --  Add Data at the end of F. It reaches the card's directory only
   --  at Sync or Close.
   procedure Write
     (V : in out Volume;
      D : in out Disk.Device;
      F : in out File;
      Data : Byte_Array;
      Stat : out Result)
     with Pre => Is_Mounted (V) and then Is_Open (F);

   --  The data out to the card, then the FAT, then F's size and time
   --  in its directory entry
   procedure Sync
     (V : in out Volume;
      D : in out Disk.Device;
      F : in out File;
      Stat : out Result)
     with Pre => Is_Mounted (V) and then Is_Open (F);

   --  Read on from where the last Read stopped: Data (Data'First ..
   --  Last); Last < Data'First at the end of the file
   procedure Read
     (V : in out Volume;
      D : in out Disk.Device;
      F : in out File;
      Data : out Byte_Array;
      Last : out Integer;
      Stat : out Result)
     with Pre => Is_Mounted (V) and then Is_Open (F);

   procedure Close
     (V : in out Volume;
      D : in out Disk.Device;
      F : in out File;
      Stat : out Result)
     with Pre => Is_Mounted (V) and then Is_Open (F),
          Post => not Is_Open (F);

   --  Every file in the root directory, as "NAME.EXT" and its size
   generic
      with procedure Visit (Name : String; Bytes : Unsigned_32);
   procedure List
     (V : in out Volume; D : in out Disk.Device; Stat : out Result)
     with Pre => Is_Mounted (V);

   --  The 11 bytes of a directory entry's name for an 8.3 name,
   --  upper-cased; False if Name isn't one
   subtype Short_Name is Byte_Array (0 .. 10);
   procedure To_Short (Name : String; S : out Short_Name;
                       Valid : out Boolean);

private
   type Volume is limited record
      Mounted : Boolean := False;
      Format : Kind := FAT32;
      Start : Block_Number := 0;  --  the volume's first block
      Per_Cluster : Positive := 1;  --  blocks
      Reserved : Unsigned_32 := 0;
      FATs : Unsigned_32 := 2;
      FAT_Blocks : Unsigned_32 := 0;
      Root_Block : Unsigned_32 := 0;  --  FAT16's fixed root
      Root_Blocks : Unsigned_32 := 0;
      Root_First : Unsigned_32 := 0;  --  FAT32's root cluster
      Data_Block : Unsigned_32 := 0;
      Count : Unsigned_32 := 0;  --  data clusters
      Hint : Unsigned_32 := 2;  --  where to look for a free one
      Cache : Block := [others => 0];
      Cached : Block_Number := 0;
      Valid : Boolean := False;
      Dirty : Boolean := False;
   end record;

   type File is limited record
      Open : Boolean := False;
      How : Mode := Read;
      Entry_B : Block_Number := 0;  --  the directory entry's block
      Entry_I : Natural := 0;  --  and its place in the block
      First : Unsigned_32 := 0;  --  the first cluster, 0 if none
      Current : Unsigned_32 := 0;  --  the cluster Pos is in
      Length : Unsigned_32 := 0;
      Pos : Unsigned_32 := 0;  --  for reading
   end record;

   function Is_Mounted (V : Volume) return Boolean is (V.Mounted);
   function Format_Of (V : Volume) return Kind is (V.Format);
   function Cluster_Bytes (V : Volume) return Positive is
     (V.Per_Cluster * Block_Size);
   function Clusters (V : Volume) return Unsigned_32 is (V.Count);
   function Is_Open (F : File) return Boolean is (F.Open);
   function Size (F : File) return Unsigned_32 is (F.Length);
end Keel.FS.FAT;
