type Reply_Kind is (Ok, Err, None);

type Reply is record
   Kind : Reply_Kind := None;
   Has_Value : Boolean := False;
   N : Value := 0;
end record;

--  "ok" and "ok 1234" are Ok, the second with N = 1234; "err ..."
--  is Err; anything else, including "ok" with a bad number or one
--  longer than nine digits, is None
function Parse_Reply (Line : String) return Reply
  with Post =>
    (if Parse_Reply'Result.Kind /= Ok
     then not Parse_Reply'Result.Has_Value);
