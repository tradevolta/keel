function Chunk (Offset, Length : Natural) return Positive is
  (Natural'Min (Length, Page - Offset mod Page))
  with Pre => Geometry_OK and then Length >= 1,
       Post => Chunk'Result <= Length
               and then Offset mod Page + Chunk'Result <= Page;
