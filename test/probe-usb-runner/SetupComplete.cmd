@echo off
rem probe-usb-runner (CI only): Windows Setup runs this as SYSTEM once it has finished,
rem before the sign-in screen (the specialize pass copied it here from the unattend CD).
rem guest-setup.ps1 sets the host side up and starts guest-report.ps1; its output stays in
rem C:\kit\setupcomplete.txt, which guest-disk.sh reads from the disk after the run.
powershell -NoProfile -ExecutionPolicy Bypass -File C:\kit\guest-setup.ps1 > C:\kit\setupcomplete.txt 2>&1
exit /b 0
