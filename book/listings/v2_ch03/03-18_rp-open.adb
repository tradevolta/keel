--  The PHY, controlled by this controller, with D+'s pull-up
--  under software control; VBUS taken as present, since the
--  Pico 2 W runs from it (12.7.2.2.1)
USB_Periph.USB_MUXING := (TO_PHY => True, SOFTCON => True,
                          others => <>);
USB_Periph.USB_PWR := (VBUS_DETECT => True,
                       VBUS_DETECT_OVERRIDE_EN => True,
                       others => <>);
--  A device, out of isolation: PHY_ISO resets to 1 on RP2350
USB_Periph.MAIN_CTRL := (CONTROLLER_EN => True,
                         HOST_NDEVICE => False,
                         PHY_ISO => False,
                         others => <>);
--  BUFF_STATUS for every EP0 buffer; a device's D+ and D- need
--  no pull-downs, and the pull-up waits for Connect
USB_Periph.SIE_CTRL := (EP0_INT_1BUF => True,
                        PULLDOWN_EN => False,
                        others => <>);
