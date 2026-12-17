; ZARBA 5v5 — Windows installer (Inno Setup 6.3+)
; Yig'ish:  iscc /DAppVersion=1.0.0 installer\windows\zarba5v5.iss
; Natija:   dist\zarba5v5-setup-<versiya>.exe

#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#ifndef SourceExe
  #define SourceExe "..\..\build\zarba5v5.exe"
#endif

#define AppName      "ZARBA 5v5"
#define AppExe       "zarba5v5.exe"
#define AppPublisher "ZARBA"

[Setup]
; Ilovaning o'zgarmas identifikatori — YANGILANISH (update) shunga qarab ishlaydi, o'zgartirmang!
AppId={{B4C6D1F2-5A7E-4E9B-9F3A-2D8C1E7A5B60}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#AppPublisher}
AppComments=5 ga 5 taktik otishma — botlar, 1 ga 1 va hotspot/Wi-Fi multiplayer
VersionInfoVersion={#AppVersion}.0
VersionInfoCompany={#AppPublisher}
VersionInfoProductName={#AppName}
VersionInfoDescription={#AppName} o'rnatuvchisi
VersionInfoCopyright=Copyright (C) {#AppPublisher}

DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
DisableDirPage=auto
UsePreviousAppDir=yes

UninstallDisplayName={#AppName}
UninstallDisplayIcon={app}\{#AppExe}

OutputDir=..\..\dist
OutputBaseFilename=zarba5v5-setup-{#AppVersion}
SetupIconFile=..\..\icon.ico

Compression=lzma2/ultra64
SolidCompression=yes
LZMAUseSeparateProcess=yes

ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0

; Admin sifatida o'rnatadi (Program Files + firewall qoidasi); xohlasa foydalanuvchi "faqat men uchun"ni tanlay oladi
PrivilegesRequired=admin
PrivilegesRequiredOverridesAllowed=dialog

WizardStyle=modern
WizardImageFile=wizard-164x314.bmp,wizard-328x628.bmp
WizardSmallImageFile=wizard-small-55.bmp,wizard-small-110.bmp
WizardImageBackColor=$0C0E14

CloseApplications=yes
RestartApplications=no
ShowLanguageDialog=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
english.TaskDesktop=Ish stolida yorliq yaratish
english.TaskFirewall=Windows Firewall'da o'yin uchun ruxsat qo'shish (Wi-Fi / hotspot multiplayer uchun kerak)
english.RunApp=ZARBA 5v5 ni hozir ishga tushirish
english.GroupShortcuts=Yorliqlar:
english.GroupNetwork=Tarmoq:

[Tasks]
Name: "desktopicon"; Description: "{cm:TaskDesktop}"; GroupDescription: "{cm:GroupShortcuts}"
Name: "firewall"; Description: "{cm:TaskFirewall}"; GroupDescription: "{cm:GroupNetwork}"; Check: IsAdminInstallMode

[Files]
Source: "{#SourceExe}"; DestDir: "{app}"; DestName: "{#AppExe}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"; IconFilename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; IconFilename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
; Eski qoida bo'lsa takrorlanmasligi uchun avval o'chiriladi
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""{#AppName}"" program=""{app}\{#AppExe}"""; Flags: runhidden; Tasks: firewall
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall add rule name=""{#AppName}"" dir=in action=allow program=""{app}\{#AppExe}"" enable=yes profile=private,public"; Flags: runhidden; Tasks: firewall
Filename: "{app}\{#AppExe}"; Description: "{cm:RunApp}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""{#AppName}"" program=""{app}\{#AppExe}"""; Flags: runhidden; RunOnceId: "DelFirewallRule"
