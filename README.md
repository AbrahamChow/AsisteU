# AsisteU

Sistema de asistencia académica universitaria para la Universidad Tecnológica de los Andes (filial Cusco), 2026.

AsisteU registra la asistencia de alumnos y docentes con **reconocimiento facial** en un kiosco, controla el ingreso y salida de **visitantes**, y permite a los alumnos consultar su asistencia y justificar faltas desde una **app Android**.

## Componentes

| Parte | Tecnología | Carpeta |
| --- | --- | --- |
| App de escritorio (kiosco y administración) | Flutter para Windows, patrón MVC | `lib/` |
| Motor de reconocimiento facial | Python + OpenCV (YuNet + SFace) | `tools/face_server.py` |
| App del alumno | Flutter para Android | `lib/movil/` |
| Base de datos | SQLite (archivo local) | `lib/services/almacenamiento_service.dart` |

### Estructura MVC

- `lib/models` — entidades y base de datos.
- `lib/controllers` — reglas de negocio (asistencia, justificaciones, horarios, visitantes, usuarios).
- `lib/views` — pantallas.
- `lib/services` — cámara, motor facial, almacenamiento y servicio para la app móvil.

## Funciones principales

- **Asistencia** por rostro en el kiosco, con horario y aula del curso.
- **Visitantes**: foto, datos y motivo de visita; la salida se registra reconociendo su rostro.
- **Administración**: personas, carreras, cursos, secciones, horarios por carrera, reportes.
- **Justificaciones** de inasistencia con aprobación y foto del certificado.
- **Alerta del 30 %** de inasistencias por curso.
- **App Android del alumno**: asistencia por curso, horario del día y envío de justificaciones. Se conecta a la PC del kiosco por la red local (puerto 8780). No marca asistencia: eso solo se hace con el rostro.

## Cómo ejecutarlo

Requisitos: [Flutter](https://docs.flutter.dev/get-started/install) 3.x y Python 3.12.

```powershell
# Motor facial (una sola vez)
py -m venv tools\.venv
tools\.venv\Scripts\pip install -r tools\requirements.txt

# App de escritorio
flutter pub get
flutter run -d windows
```

La app de escritorio inicia el motor facial y el servicio para celulares por su cuenta.
Usuario inicial: `admin` / `admin`.

### App Android del alumno

```powershell
flutter build apk --release -t lib/movil/main_movil.dart
```

En el menú inicial de la PC, el botón del celular muestra la dirección que se escribe en la app. El celular y la PC deben estar en la misma red Wi-Fi.

### Instalador de Windows

`instalador/asisteu.iss` (Inno Setup 6) genera un instalador que trae la app, el motor facial con un Python portátil (OpenCV y NumPy), los modelos y las librerías de Visual C++: la PC de destino no necesita instalar nada más. Las instrucciones para preparar los archivos están al inicio del script.

### Pruebas

```powershell
flutter test
```

## Equipo de trabajo — Grupo 2

- Abraham Loayza Mendoza
- Diego Lazo Ñaccha
- Mirelia Milagros Miranda Esquivel
- Juan Farith Tapia Ore
- Adrian Alexander Huarancca Checmapocco

Escuela Profesional de Ingeniería de Sistemas — Ingeniería de Software. Docente: Mg. Moisés Roldán Medina.
