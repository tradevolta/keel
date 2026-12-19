# Build the Wi-Fi request for this crate's board. On the
# NUCLEO-G474RE the compiler is expected to refuse it.
gprbuild -q -P *.gpr wifi_console.adb
