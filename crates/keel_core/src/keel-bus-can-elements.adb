--  SPDX-License-Identifier: Apache-2.0
package body Keel.Bus.CAN.Elements
  with SPARK_Mode
is
   procedure Header_Round_Trip (Id : Identifier; Remote : Boolean) is
      W : constant Word := Header (Id, Remote);
   begin
      case Id.Kind is
         when Standard_Format =>
            pragma Assert (Word (Id.Base) * 2**18 < 2**29);
            pragma Assert ((W and XTD) = 0);
            pragma Assert (W / 2**18 = Word (Id.Base)
                           or else W / 2**18 = Word (Id.Base) + 2**11);
            pragma Assert (((W / 2**18) and (2**11 - 1)) = Word (Id.Base));
         when Extended_Format =>
            pragma Assert ((W and XTD) /= 0);
            pragma Assert ((W and (2**29 - 1)) = Word (Id.Full));
      end case;
   end Header_Round_Trip;

   function To_Tx (F : Frame) return Element is
      E : Element := [others => 0];
   begin
      E (0) := Header (F.Id, F.Remote);
      E (1) := Word (F.Length) * 2**16;
      for I in Payload'Range loop
         E (2 + I / 4) := E (2 + I / 4)
           or Interfaces.Shift_Left (Word (F.Data (I)), 8 * (I mod 4));
      end loop;
      return E;
   end To_Tx;

   function From_Rx (E : Element) return Frame is
      DLC : constant Natural := Natural ((E (1) / 2**16) and 16#F#);
      F   : Frame :=
        (Id     => Id_Of (E (0)),
         Remote => (E (0) and RTR) /= 0,
         Length => Natural'Min (DLC, 8),
         Data   => [others => 0]);
   begin
      if not F.Remote then
         for I in 0 .. F.Length - 1 loop
            pragma Loop_Invariant
              (for all J in Payload'Range =>
                 (if J >= I then F.Data (J) = 0));
            F.Data (I) := Byte
              (Interfaces.Shift_Right (E (2 + I / 4), 8 * (I mod 4))
               and 16#FF#);
         end loop;
      end if;
      return F;
   end From_Rx;
end Keel.Bus.CAN.Elements;
