--  SPDX-License-Identifier: Apache-2.0
--  An in-memory Stream_Handle for the MQTT tests: what the test puts
--  in comes out of Read, a little at a time if asked, and Write keeps
--  what the client sends.
with Keel.Net;        use Keel.Net;
with Keel.Net.Stream; use Keel.Net.Stream;

package Pipes is
   type Pipe is new Stream_Handle with record
      Open        : Boolean := True;
      Input       : Byte_Array (0 .. 8191) := [others => 0];
      In_First    : Natural := 0;
      In_Length   : Natural := 0;
      Read_Limit  : Natural := Natural'Last;
      Output      : Byte_Array (0 .. 8191) := [others => 0];
      Out_Length  : Natural := 0;
      Write_Limit : Natural := Natural'Last;
   end record;

   overriding procedure Read
     (S : in out Pipe; Data : out Byte_Array; Got : out Natural;
      Stat : out Net_Status);
   overriding procedure Write
     (S : in out Pipe; Data : Byte_Array; Sent : out Natural;
      Stat : out Net_Status);
   overriding function Is_Open (S : Pipe) return Boolean is (S.Open);
   overriding function Available_Of (S : Pipe) return Natural is
     (S.In_Length);
   overriding function Space_Of (S : Pipe) return Natural is
     (S.Output'Length - S.Out_Length);

   procedure Feed (S : in out Pipe; Data : Byte_Array);
   --  What the client sent since the last Take
   function Take (S : in out Pipe) return Byte_Array;
end Pipes;
