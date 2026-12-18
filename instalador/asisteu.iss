; Instalador de AsisteU (Inno Setup 6) - Grupo 2, UTEA 2026.
;
; Instala la app de escritorio con todo lo que necesita para funcionar sin
; instalar nada más: el motor de reconocimiento facial con un Python portátil
; que ya trae OpenCV y NumPy, sus modelos y las librerías de Visual C++.
;
; Antes de compilar, build\instalador\programa debe contener:
;   - el contenido de build\windows\x64\runner\Release
;     (flutter build windows --release)
;   - msvcp140.dll, vcruntime140.dll y vcruntime140_1.dll
;   - tools\face_server.py, tools\requirements.txt y tools\models\*.onnx
;   - tools\python: Python 3.12 portátil con cv2 y numpy en Lib\site-packages
; Compilar: ISCC.exe instalador\asisteu.iss

#define AppNombre "AsisteU"
#define AppVersion "1.0.0"
#define Origen "..\build\instalador\programa"

[Setup]
AppId={{6B0F2D1E-4C8A-4E57-9B1D-3A51E7E0C202}
AppName={#AppNombre}
AppVersion={#AppVersion}
AppVerName={#AppNombre} {#AppVersion}
AppPublisher=Grupo 2 - Ingeniería de Sistemas, UTEA
AppComments=Sistema de asistencia académica con reconocimiento facial
; Se instala para el usuario (sin pedir administrador): el motor facial
; guarda los rostros registrados dentro de su carpeta.
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\AsisteU
DefaultGroupName=AsisteU
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\build\instalador
OutputBaseFilename=Instalador - Grupo 2 - Asiste U
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\asisteu.exe
UninstallDisplayName={#AppNombre}
WizardStyle=modern
Compression=lzma2/ultra64
SolidCompression=yes
CloseApplications=yes

[Languages]
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "escritorio"; Description: "Crear un acceso directo en el escritorio"; GroupDescription: "Accesos directos:"

[Files]
Source: "{#Origen}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\AsisteU"; Filename: "{app}\asisteu.exe"; WorkingDir: "{app}"
Name: "{group}\Desinstalar AsisteU"; Filename: "{uninstallexe}"
Name: "{autodesktop}\AsisteU"; Filename: "{app}\asisteu.exe"; WorkingDir: "{app}"; Tasks: escritorio

[Run]
Filename: "{app}\asisteu.exe"; WorkingDir: "{app}"; Description: "Abrir AsisteU"; Flags: nowait postinstall skipifsilent

[UninstallRun]
; Cierra la app y el motor facial antes de borrar sus archivos.
Filename: "powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -Command ""Get-Process | Where-Object {{ $_.Path -like '{app}\*' } | Stop-Process -Force"""; Flags: runhidden; RunOnceId: "CerrarAsisteU"

[UninstallDelete]
; Lo que crea el motor facial al usarse (rostros y cachés).
Type: filesandordirs; Name: "{app}\tools\rostros"
Type: filesandordirs; Name: "{app}\tools\__pycache__"
Type: filesandordirs; Name: "{app}\tools\python\Lib\__pycache__"

[Code]
// Al reinstalar o actualizar, cierra la app y el motor si están abiertos.
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Codigo: Integer;
begin
  Exec('powershell.exe',
    '-NoProfile -ExecutionPolicy Bypass -Command "Get-Process | Where-Object { $_.Path -like ''' +
    ExpandConstant('{app}') + '\*'' } | Stop-Process -Force"',
    '', SW_HIDE, ewWaitUntilTerminated, Codigo);
  Result := '';
end;
