--  One packet of a data stage of Total bytes, Sent of them gone:
--  at most Max_Packet bytes. The stage ends with a short packet,
--  which may be empty, or when the host has all it asked for
--  (5.5.3, 8.5.3): Last says this packet is the final one.
type Chunk is record
   Length : Packet_Length := 0;
   Last   : Boolean       := True;
end record;

function Next (Total, Sent : Natural; Asked : Word) return Chunk
  with Pre  => Total <= Natural (Asked) and then Sent <= Total,
       Post => Next'Result.Length
                 = Natural'Min (Max_Packet, Total - Sent)
               and then Next'Result.Last
                 = (Next'Result.Length < Max_Packet
                    or else Sent + Next'Result.Length
                            = Natural (Asked));
