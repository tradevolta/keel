package Keel.FS.KV
  with SPARK_Mode
is
   Max_Key : constant := 16;
   Max_Value : constant := 64;
   subtype Value_Buffer is Byte_Array (0 .. Max_Value - 1);

   --  The region the store needs: two to 64 sectors of 256 bytes to
   --  64 KB, each a whole number of program units
   function Geometry_OK return Boolean is
     (Flash.Sectors in 2 .. 64
      and then Flash.Sector_Size in 256 .. 65_536
      and then Keel.Flash.Aligned (Flash.Sector_Size));

   type Store is limited private;
   function Is_Mounted (S : Store) return Boolean;

   --  Find the newest sector with a valid header and read its
   --  records. A region with no valid header is formatted.
   procedure Mount (S : in out Store; Stat : out Result)
     with Pre => Geometry_OK,
          Post => Is_Mounted (S) = (Stat = Ok);

   --  Erase every sector and start again, empty
   procedure Format (S : in out Store; Stat : out Result)
     with Pre => Geometry_OK,
          Post => Is_Mounted (S) = (Stat = Ok);

   --  The newest value for Key, in Value (0 .. Length - 1)
   procedure Get
     (S : Store;
      Key : String;
      Value : out Value_Buffer;
      Length : out Natural;
      Stat : out Result)
     with Pre => Geometry_OK and then Is_Mounted (S),
          Post => Length <= Max_Value;

   procedure Put
     (S : in out Store;
      Key : String;
      Value : Byte_Array;
      Stat : out Result)
     with Pre => Geometry_OK and then Is_Mounted (S),
          Post => Is_Mounted (S);

   procedure Delete (S : in out Store; Key : String; Stat : out Result)
     with Pre => Geometry_OK and then Is_Mounted (S),
          Post => Is_Mounted (S);

   --  Every key that has a value, oldest first
   generic
      with procedure Visit (Key : String; Value : Byte_Array);
   procedure Iterate (S : Store)
     with Pre => Geometry_OK and then Is_Mounted (S);

   --  Bytes used in the active sector, its size, the sector, the
   --  compactions since the region was formatted (each one erase),
   --  and the records Mount found torn by a power cut
   function Used (S : Store) return Natural;
   function Capacity return Natural is (Flash.Sector_Size);
   function Active_Sector (S : Store) return Natural;
   function Generation (S : Store) return Unsigned_32;
   function Torn_Records (S : Store) return Natural;

private
