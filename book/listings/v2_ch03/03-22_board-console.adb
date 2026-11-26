procedure Write (Text : String) renames Pad_USB.Console.Write;
procedure Read (C : out Character; Got : out Boolean)
  renames Pad_USB.Console.Read;
function Space return Natural renames Pad_USB.Console.Space;

function Console_Name return String is
  ("USB CDC-ACM on the micro-USB socket");
function Console_Mode return Keel.Bus.UART.Mode is
  (Keel.Bus.UART.Polled);
function Console_Counts return Keel.Bus.UART.Counts is
  ((Received => Pad_USB.Console.Statistics.Received,
    Sent => Pad_USB.Console.Statistics.Sent,
    Dropped => Pad_USB.Console.Statistics.Dropped,
    others => 0));
function Console_Baud return Natural is
  (Natural (Unsigned_32'Min (Pad_USB.Console.Coding.Rate,
                             Unsigned_32 (Natural'Last))));
function Console_Divisor return Natural is (0);
