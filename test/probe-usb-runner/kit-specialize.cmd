@echo off
rem probe-usb-runner (CI only): autounattend.xml's specialize pass runs this from the unattend CD
rem (RunSynchronous Order 4), the CD's drive as %1. It puts the probe's side in place: C:\kit\ (the
rem guest's two scripts) and Windows Setup's SetupComplete.cmd; its trace is C:\kit-specialize.txt.
rem A file, not one command line: Setup refuses a RunSynchronousCommand Path over 259 characters
rem (probe v6, run 46220512161: 277, "Value is invalid", and Setup stopped).
(
  echo from %1
  mkdir C:\kit
  copy /y %1\guest-setup.ps1 C:\kit\
  copy /y %1\guest-report.ps1 C:\kit\
  mkdir C:\Windows\Setup\Scripts
  copy /y %1\SetupComplete.cmd C:\Windows\Setup\Scripts\
) > C:\kit-specialize.txt 2>&1
exit /b 0
