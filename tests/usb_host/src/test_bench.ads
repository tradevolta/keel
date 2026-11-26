--  SPDX-License-Identifier: Apache-2.0
--  The model controller the test's USB_Port body drives, and the
--  host side of it for the test itself
with USB_Model;

package Test_Bench is
   Model : USB_Model.Controller;
   --  Open fails while this is set, as a dead clock would
   Refuse_Open : Boolean := False;
end Test_Bench;
