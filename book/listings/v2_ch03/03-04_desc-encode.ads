--  The lengths of L (L'First .. Upto), and of the whole list
function Sum (L : Item_List; Upto : Natural) return Natural is
  (if Upto < L'First then 0
   else Sum (L, Upto - 1) + Length_Of (L (Upto)))
  with Pre                =>
         Upto <= L'Last and then Upto + 1 >= L'First,
       Post               => Sum'Result <= 9 * (Upto + 1 - L'First),
       Subprogram_Variant => (Decreases => Upto);

function Total_Length (L : Item_List) return Natural is
  (if L'Length = 0 then 0 else Sum (L, L'Last));

--  bNumInterfaces: the interfaces with alternate setting 0
function Interfaces_In
  (L : Item_List; Upto : Natural) return Natural
is (if Upto < L'First then 0
    else Interfaces_In (L, Upto - 1)
         + (if L (Upto).Kind = Interface_Item
              and then L (Upto).Alternate = 0 then 1 else 0))
  with Pre                =>
         Upto <= L'Last and then Upto + 1 >= L'First,
       Post               =>
         Interfaces_In'Result <= Upto + 1 - L'First,
       Subprogram_Variant => (Decreases => Upto);

--  The configuration descriptor and everything after it, in
--  order. Into (Into'First .. Last) is the result.
procedure Encode
  (L    : Item_List;
   Into : out Byte_Array;
   Last : out Natural)
  with Pre  => L'Length >= 1
               and then L (L'First).Kind = Configuration
               and then Into'First = 0
               and then Into'Last >= Total_Length (L) - 1,
       Post => Last + 1 = Total_Length (L)
               and then Into (0) = 9
               and then Into (1) = Configuration_Type
               and then To_Word (Into (2), Into (3))
                        = Word (Total_Length (L))
               and then Natural (Into (4))
                        = Interfaces_In (L, L'Last);

--  A configuration the host can read: one Configuration item,
--  first; each interface followed by as many endpoints as it
--  says; no endpoint 0 and no address twice
function Well_Formed (L : Item_List) return Boolean;
