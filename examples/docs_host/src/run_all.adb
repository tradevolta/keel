--  SPDX-License-Identifier: Apache-2.0
--  Run every host example in turn: what CI runs.
with Ada.Text_IO;
with Host_ADL;
with Host_Fake_GPIO;
with Host_Fake_I2C;
with Host_Filter_PID;
with Host_Parsing;

procedure Run_All is
begin
   Host_Filter_PID;
   Host_Parsing;
   Host_Fake_GPIO;
   Host_Fake_I2C;
   Host_ADL;
   Ada.Text_IO.Put_Line ("docs_host: all examples ran");
end Run_All;
