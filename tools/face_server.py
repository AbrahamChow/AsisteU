import argparse
import json
import os
import re
import shutil
import threading
import time
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

import cv2
import numpy as np

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
TAMANO_ROSTRO = 200
PATRON_DNI = re.compile(r"[0-9A-Za-z]{4,20}")

CARPETA_MODELOS = os.path.join(BASE_DIR, "models")
MODELO_YUNET = os.path.join(CARPETA_MODELOS, "face_detection_yunet_2023mar.onnx")
MODELO_SFACE = os.path.join(CARPETA_MODELOS, "face_recognition_sface_2021dec.onnx")
URL_YUNET = (
    "https://media.githubusercontent.com/media/opencv/opencv_zoo/main/"
    "models/face_detection_yunet/face_detection_yunet_2023mar.onnx"
)
URL_SFACE = (
    "https://media.githubusercontent.com/media/opencv/opencv_zoo/main/"
    "models/face_recognition_sface/face_recognition_sface_2021dec.onnx"
)
UMBRAL_SFACE_POR_DEFECTO = 0.363

# Versión del protocolo: la app reinicia un servidor más antiguo.
VERSION = 2

# Los rostros de visitantes se guardan con este prefijo y forman un grupo
# aparte: el terminal de Asistencia nunca los reconoce y el de visitantes solo
# busca entre ellos.
PREFIJO_VISITANTE = "VISITA"
GRUPO_PERSONAS = "personas"
GRUPO_VISITANTES = "visitantes"


def es_visitante(clave):
    return (clave or "").upper().startswith(PREFIJO_VISITANTE)


def del_grupo(clave, grupo):
    return es_visitante(clave) == (grupo == GRUPO_VISITANTES)


def _imprimir(mensaje):
    # La app lanza este proceso con pipes; si la app termina, stdout se
    # cierra y un print normal tumbaría el hilo que atiende la petición.
    try:
        print(mensaje, flush=True)
    except (OSError, ValueError):
        pass


def _asegurar_modelo(ruta, url):
    if os.path.isfile(ruta) and os.path.getsize(ruta) > 0:
        return True
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    temporal = ruta + ".descarga"
    try:
        _imprimir(f"[face] Descargando {os.path.basename(ruta)}…")
        peticion = urllib.request.Request(
            url, headers={"User-Agent": "AsisteU/1.0"}
        )
        with urllib.request.urlopen(peticion, timeout=180) as origen:
            with open(temporal, "wb") as destino:
                shutil.copyfileobj(origen, destino)
        os.replace(temporal, ruta)
        return True
    except Exception as error:
        _imprimir(
            f"[face] No se pudo descargar {os.path.basename(ruta)}: {error}"
        )
        try:
            os.remove(temporal)
        except OSError:
            pass
        return False


class MotorFacial:
    def __init__(self, carpeta, umbral=75.0, umbral_sface=UMBRAL_SFACE_POR_DEFECTO):
        self.carpeta = carpeta
        self.umbral = float(umbral)
        self.umbral_sface = float(umbral_sface)
        self.candado = threading.Lock()
        self.clahe = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(8, 8))
        self.detector = cv2.CascadeClassifier(
            cv2.data.haarcascades + "haarcascade_frontalface_default.xml"
        )
        self.detector_yunet = None
        self.sface = None
        self.reconocedor = None
        self.etiquetas = {}
        self.embeddings = {}
        self.entrenado = False
        self.personas = 0
        self.visitantes = 0
        self.muestras = 0
        self.entrenado_en = None
        # Mientras es True se están cargando (o descargando) los modelos; el
        # servidor ya responde /estado para que la app no crea que falló.
        self.cargando = True
        os.makedirs(self.carpeta, exist_ok=True)

    def preparar(self):
        """Carga los modelos y entrena. Puede tardar si hay que descargarlos."""
        try:
            self._cargar_dnn()
            self.entrenar()
        except Exception as error:
            _imprimir(f"[face] Error al preparar el motor: {error}")
        finally:
            self.cargando = False
            _imprimir("[face] Motor listo.")

    def _cargar_dnn(self):
        try:
            if not _asegurar_modelo(MODELO_YUNET, URL_YUNET):
                return
            if not _asegurar_modelo(MODELO_SFACE, URL_SFACE):
                return
            self.detector_yunet = cv2.FaceDetectorYN.create(
                MODELO_YUNET, "", (320, 320), 0.7, 0.3, 5000
            )
            self.sface = cv2.FaceRecognizerSF.create(MODELO_SFACE, "")
            _imprimir(
                "[face] Modelos YuNet + SFace cargados (detección DNN)."
            )
        except Exception as error:
            self.detector_yunet = None
            self.sface = None
            _imprimir(
                f"[face] YuNet/SFace no disponible, se usa Haar+LBPH: {error}"
            )

    def _conteos(self, grupo=GRUPO_PERSONAS):
        conteo = {}
        for dni in sorted(os.listdir(self.carpeta)):
            ruta = os.path.join(self.carpeta, dni)
            if not os.path.isdir(ruta) or not del_grupo(dni, grupo):
                continue
            total = len(
                [
                    archivo
                    for archivo in os.listdir(ruta)
                    if archivo.lower().endswith((".jpg", ".jpeg", ".png"))
                ]
            )
            if total:
                conteo[dni] = total
        return conteo

    def _estado_interno(self):
        return {
            "ok": True,
            "cargando": self.cargando,
            "motor": "opencv-sface" if self.sface is not None else "opencv-lbph",
            "detector": "yunet" if self.detector_yunet is not None else "haar",
            "version": VERSION,
            "entrenado": self.entrenado and self.personas > 0,
            "personas": self.personas,
            "visitantes": len(self._conteos(GRUPO_VISITANTES)),
            "muestras": self.muestras,
            "umbral": self.umbral,
            "umbral_sface": self.umbral_sface,
            "rostros": self._conteos(),
            "actualizado": self.entrenado_en,
        }

    def _color_mejorado(self, frame):
        lab = cv2.cvtColor(frame, cv2.COLOR_BGR2LAB)
        luminancia, canal_a, canal_b = cv2.split(lab)
        luminancia = self.clahe.apply(luminancia)
        return cv2.cvtColor(
            cv2.merge((luminancia, canal_a, canal_b)), cv2.COLOR_LAB2BGR
        )

    def _gris_mejorado(self, frame):
        gris = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
        return self.clahe.apply(gris)

    def _detectar_yunet(self, imagen):
        alto, ancho = imagen.shape[:2]
        self.detector_yunet.setInputSize((ancho, alto))
        _, caras = self.detector_yunet.detect(imagen)
        if caras is None or len(caras) == 0:
            return None, 0
        mejor = max(caras, key=lambda cara: float(cara[2]) * float(cara[3]))
        return mejor, len(caras)

    def _detectar_haar(self, gris):
        caras = self.detector.detectMultiScale(
            gris, scaleFactor=1.05, minNeighbors=4, minSize=(60, 60)
        )
        if len(caras) == 0:
            return None, 0
        mejor = max(caras, key=lambda cara: int(cara[2]) * int(cara[3]))
        return mejor, len(caras)

    def _detectar(self, frame):
        if self.detector_yunet is not None:
            return self._detectar_yunet(self._color_mejorado(frame))
        return self._detectar_haar(self._gris_mejorado(frame))

    def _recortar(self, frame, cara):
        alto, ancho = frame.shape[:2]
        x, y, w, h = (int(valor) for valor in cara[:4])
        margen_x = int(w * 0.2)
        margen_y = int(h * 0.2)
        x0 = max(0, x - margen_x)
        y0 = max(0, y - margen_y)
        x1 = min(ancho, x + w + margen_x)
        y1 = min(alto, y + h + margen_y)
        if x1 <= x0 or y1 <= y0:
            return None
        return frame[y0:y1, x0:x1]

    def _rostro_lbph(self, imagen):
        gris = cv2.cvtColor(imagen, cv2.COLOR_BGR2GRAY)
        gris = self.clahe.apply(gris)
        return cv2.resize(gris, (TAMANO_ROSTRO, TAMANO_ROSTRO))

    def _vector(self, imagen_mejorada, cara):
        try:
            alineado = self.sface.alignCrop(imagen_mejorada, cara)
            vector = self.sface.feature(alineado).flatten().astype(np.float32)
            norma = float(np.linalg.norm(vector))
            return vector / norma if norma > 0 else None
        except cv2.error:
            return None

    def _embedding(self, imagen):
        if self.sface is None or self.detector_yunet is None:
            return None
        mejorada = self._color_mejorado(imagen)
        cara, _ = self._detectar_yunet(mejorada)
        if cara is None:
            return None
        return self._vector(mejorada, cara)

    def _leer_dataset(self):
        imagenes = []
        etiquetas = []
        mapa = {}
        embeddings = {}
        indice = 0
        for dni in sorted(os.listdir(self.carpeta)):
            ruta = os.path.join(self.carpeta, dni)
            if not os.path.isdir(ruta):
                continue
            archivos = [
                archivo
                for archivo in os.listdir(ruta)
                if archivo.lower().endswith((".jpg", ".jpeg", ".png"))
            ]
            if not archivos:
                continue
            mapa[indice] = dni
            for archivo in sorted(archivos):
                imagen = cv2.imread(os.path.join(ruta, archivo))
                if imagen is None:
                    continue
                imagenes.append(self._rostro_lbph(imagen))
                etiquetas.append(indice)
                vector = self._embedding(imagen)
                if vector is not None:
                    embeddings.setdefault(dni, []).append(vector)
            indice += 1
        return imagenes, etiquetas, mapa, embeddings

    def estado(self):
        with self.candado:
            return self._estado_interno()

    def entrenar(self):
        with self.candado:
            imagenes, etiquetas, mapa, embeddings = self._leer_dataset()
            self.embeddings = embeddings
            self.etiquetas = mapa
            self.personas = len(
                [clave for clave in mapa.values() if not es_visitante(clave)]
            )
            self.muestras = len(imagenes)
            if not imagenes:
                self.reconocedor = None
                self.entrenado = False
                self.entrenado_en = None
                return self._estado_interno()
            reconocedor = cv2.face.LBPHFaceRecognizer_create(
                radius=1, neighbors=8, grid_x=8, grid_y=8
            )
            reconocedor.train(imagenes, np.array(etiquetas, dtype=np.int32))
            self.reconocedor = reconocedor
            self.entrenado = True
            self.entrenado_en = time.strftime("%Y-%m-%dT%H:%M:%S")
            return self._estado_interno()

    def registrar(self, dni, frame, indice=None):
        if not PATRON_DNI.fullmatch(dni or ""):
            return {
                "ok": False,
                "detectado": False,
                "mensaje": "El DNI o código no es válido.",
            }
        if self.cargando:
            return {
                "ok": False,
                "detectado": False,
                "mensaje": "El motor facial se está preparando. Espera unos segundos.",
            }
        with self.candado:
            cara, caras = self._detectar(frame)
            if cara is None:
                return {
                    "ok": False,
                    "detectado": False,
                    "rostros": caras,
                    "mensaje": "No se detectó ningún rostro. Acérquese y mire a la cámara.",
                }
            recorte = self._recortar(frame, cara)
            if recorte is None:
                return {
                    "ok": False,
                    "detectado": False,
                    "rostros": caras,
                    "mensaje": "No se pudo recortar el rostro. Intente de nuevo.",
                }
            carpeta = os.path.join(self.carpeta, dni)
            os.makedirs(carpeta, exist_ok=True)
            if indice is None:
                indice = len(
                    [
                        archivo
                        for archivo in os.listdir(carpeta)
                        if archivo.lower().endswith((".jpg", ".jpeg", ".png"))
                    ]
                )
            archivo = os.path.join(carpeta, f"muestra_{int(indice):03d}.jpg")
            cv2.imwrite(archivo, recorte)
            total = len(
                [
                    a
                    for a in os.listdir(carpeta)
                    if a.lower().endswith((".jpg", ".jpeg", ".png"))
                ]
            )
            # Un visitante debe poder ser reconocido al salir sin reentrenar
            # todo el modelo: con SFace basta con agregar su vector.
            reentrenar = False
            if es_visitante(dni):
                vector = self._embedding(recorte)
                if vector is not None:
                    self.embeddings.setdefault(dni, []).append(vector)
                elif self.sface is None:
                    reentrenar = True
        if reentrenar:
            self.entrenar()
        return {
            "ok": True,
            "detectado": True,
            "rostros": caras,
            "dni": dni,
            "indice": int(indice),
            "total": total,
        }

    def detectar(self, frame):
        """Solo cuenta los rostros de la imagen; no guarda nada."""
        if self.cargando:
            return {"ok": True, "rostros": 0, "cargando": True}
        with self.candado:
            _, caras = self._detectar(frame)
        return {"ok": True, "rostros": int(caras or 0)}

    def reconocer(self, frame, grupo=GRUPO_PERSONAS):
        if self.cargando:
            return {
                "ok": True,
                "reconocido": False,
                "motivo": "cargando",
                "rostros": 0,
                "dni": None,
            }
        with self.candado:
            cara, caras = self._detectar(frame)
            if cara is None:
                return {
                    "ok": True,
                    "reconocido": False,
                    "motivo": "sin_rostro",
                    "rostros": 0,
                    "dni": None,
                }
            candidatos = {
                clave: vectores
                for clave, vectores in self.embeddings.items()
                if del_grupo(clave, grupo) and vectores
            }
            hay_lbph = self.entrenado and any(
                del_grupo(clave, grupo) for clave in self.etiquetas.values()
            )
            if not candidatos and not hay_lbph:
                return {
                    "ok": True,
                    "reconocido": False,
                    "motivo": "sin_modelo",
                    "rostros": caras,
                    "dni": None,
                }
            if self.sface is not None and candidatos:
                mejorada = self._color_mejorado(frame)
                vector = self._vector(mejorada, cara)
                if vector is not None:
                    mejor_dni = None
                    mejor_similitud = -1.0
                    for dni, vectores in candidatos.items():
                        similitud = max(
                            float(np.dot(vector, otro)) for otro in vectores
                        )
                        if similitud > mejor_similitud:
                            mejor_dni = dni
                            mejor_similitud = similitud
                    reconocido = (
                        mejor_dni is not None
                        and mejor_similitud >= self.umbral_sface
                    )
                    return {
                        "ok": True,
                        "reconocido": reconocido,
                        "motivo": "ok" if reconocido else "desconocido",
                        "dni": mejor_dni if reconocido else None,
                        "distancia": round(1.0 - mejor_similitud, 3),
                        "similitud": round(mejor_similitud, 3),
                        "umbral": self.umbral_sface,
                        "motor": "sface",
                        "rostros": caras,
                    }
            if self.reconocedor is not None and hay_lbph:
                recorte = self._recortar(frame, cara)
                if recorte is None:
                    return {
                        "ok": True,
                        "reconocido": False,
                        "motivo": "sin_rostro",
                        "rostros": caras,
                        "dni": None,
                    }
                rostro = self._rostro_lbph(recorte)
                etiqueta, distancia = self.reconocedor.predict(rostro)
                dni = self.etiquetas.get(int(etiqueta))
                distancia = float(distancia)
                reconocido = (
                    dni is not None
                    and del_grupo(dni, grupo)
                    and distancia <= self.umbral
                )
                return {
                    "ok": True,
                    "reconocido": reconocido,
                    "motivo": "ok" if reconocido else "desconocido",
                    "dni": dni if reconocido else None,
                    "distancia": round(distancia, 2),
                    "umbral": self.umbral,
                    "motor": "lbph",
                    "rostros": caras,
                }
            return {
                "ok": True,
                "reconocido": False,
                "motivo": "sin_modelo",
                "rostros": caras,
                "dni": None,
            }

    def olvidar(self, dni):
        if not PATRON_DNI.fullmatch(dni or ""):
            return {"ok": False, "mensaje": "El DNI o código no es válido."}
        ruta = os.path.join(self.carpeta, dni)
        with self.candado:
            if os.path.isdir(ruta):
                shutil.rmtree(ruta)
            if es_visitante(dni) and self.sface is not None:
                # El visitante solo vive en memoria como vectores: basta con
                # quitarlos, sin reentrenar a todas las personas.
                self.embeddings.pop(dni, None)
                return self._estado_interno()
        return self.entrenar()

    def reiniciar(self):
        """Borra las muestras de todas las personas registradas."""
        borradas = 0
        with self.candado:
            for nombre in os.listdir(self.carpeta):
                ruta = os.path.join(self.carpeta, nombre)
                if os.path.isdir(ruta) and PATRON_DNI.fullmatch(nombre):
                    shutil.rmtree(ruta)
                    borradas += 1
        _imprimir(f"[face] Rostros reiniciados: {borradas} persona(s) eliminada(s).")
        return self.entrenar()

    def cambiar_umbral(self, valor):
        with self.candado:
            self.umbral = float(valor)
            return self._estado_interno()


def crear_handler(motor):
    class Handler(BaseHTTPRequestHandler):
        server_version = "AsisteUFace/1.0"

        def _cors(self):
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
            self.send_header("Access-Control-Allow-Headers", "Content-Type")

        def _json(self, datos, codigo=200):
            cuerpo = json.dumps(datos, ensure_ascii=False).encode("utf-8")
            try:
                self.send_response(codigo)
                self.send_header(
                    "Content-Type", "application/json; charset=utf-8"
                )
                self.send_header("Content-Length", str(len(cuerpo)))
                self._cors()
                self.end_headers()
                self.wfile.write(cuerpo)
            except (BrokenPipeError, ConnectionResetError):
                pass

        def _param(self, parsed, nombre):
            valores = parse_qs(parsed.query).get(nombre)
            return valores[0].strip() if valores else None

        def _cuerpo(self):
            try:
                largo = int(self.headers.get("Content-Length", "0"))
            except ValueError:
                return None
            if largo <= 0 or largo > 12_000_000:
                return None
            return self.rfile.read(largo)

        def do_OPTIONS(self):
            self.send_response(204)
            self._cors()
            self.end_headers()

        def do_GET(self):
            ruta = urlparse(self.path).path
            if ruta in ("/estado", "/salud", "/rostros"):
                self._json(motor.estado())
            else:
                self._json({"ok": False, "mensaje": "Ruta no encontrada."}, 404)

        def do_POST(self):
            parsed = urlparse(self.path)
            ruta = parsed.path
            if ruta == "/entrenar":
                self._json(motor.entrenar())
                return
            if ruta in ("/olvidar", "/reiniciar") and (
                self.headers.get("X-AsisteU") != "1"
            ):
                # Rutas que borran datos: solo la app (que envía esta cabecera).
                # Un navegador no puede enviarla desde otra página porque no
                # está permitida en Access-Control-Allow-Headers.
                self._json(
                    {"ok": False, "mensaje": "Solicitud no autorizada."}, 403
                )
                return
            if ruta == "/olvidar":
                dni = self._param(parsed, "dni")
                if not dni:
                    self._json(
                        {"ok": False, "mensaje": "Falta el DNI."}, 400
                    )
                    return
                self._json(motor.olvidar(dni))
                return
            if ruta == "/reiniciar":
                self._json(motor.reiniciar())
                return
            if ruta == "/umbral":
                valor = self._param(parsed, "valor")
                if valor is None:
                    datos = self._cuerpo()
                    if datos:
                        try:
                            valor = json.loads(datos.decode("utf-8")).get(
                                "valor"
                            )
                        except (ValueError, AttributeError):
                            valor = None
                try:
                    self._json(motor.cambiar_umbral(float(valor)))
                except (TypeError, ValueError):
                    self._json(
                        {"ok": False, "mensaje": "Umbral inválido."}, 400
                    )
                return
            if ruta in ("/reconocer", "/registrar", "/detectar"):
                datos = self._cuerpo()
                if datos is None:
                    self._json(
                        {"ok": False, "mensaje": "Imagen no recibida."}, 400
                    )
                    return
                frame = cv2.imdecode(
                    np.frombuffer(datos, dtype=np.uint8), cv2.IMREAD_COLOR
                )
                if frame is None:
                    self._json(
                        {"ok": False, "mensaje": "Imagen inválida."}, 400
                    )
                    return
                if ruta == "/detectar":
                    self._json(motor.detectar(frame))
                    return
                if ruta == "/reconocer":
                    grupo = self._param(parsed, "grupo") or GRUPO_PERSONAS
                    self._json(motor.reconocer(frame, grupo))
                    return
                dni = self._param(parsed, "dni")
                indice = self._param(parsed, "indice")
                if not dni:
                    self._json(
                        {"ok": False, "mensaje": "Falta el DNI."}, 400
                    )
                    return
                indice_int = int(indice) if indice and indice.isdigit() else None
                self._json(motor.registrar(dni, frame, indice_int))
                return
            self._json({"ok": False, "mensaje": "Ruta no encontrada."}, 404)

        def log_message(self, formato, *args):
            _imprimir("[face] " + (formato % args))

    return Handler


def main():
    parser = argparse.ArgumentParser(description="Servicio facial local de AsisteU")
    parser.add_argument("--puerto", type=int, default=8765)
    parser.add_argument("--umbral", type=float, default=75.0)
    parser.add_argument(
        "--umbral-sface", type=float, default=UMBRAL_SFACE_POR_DEFECTO
    )
    parser.add_argument("--datos", default=os.path.join(BASE_DIR, "rostros"))
    args = parser.parse_args()

    motor = MotorFacial(args.datos, args.umbral, args.umbral_sface)
    ThreadingHTTPServer.allow_reuse_address = False
    try:
        servidor = ThreadingHTTPServer(
            ("127.0.0.1", args.puerto), crear_handler(motor)
        )
    except OSError as error:
        _imprimir(
            f"[face] El puerto {args.puerto} ya está en uso por otro motor "
            f"facial: {error}"
        )
        return
    # El puerto ya está abierto; los modelos se cargan aparte para que la app
    # vea que el motor responde aunque la primera descarga tarde minutos.
    preparacion = threading.Thread(target=motor.preparar, daemon=True)
    preparacion.start()
    preparacion.join(timeout=1.0)
    estado = motor.estado()
    _imprimir(
        f"[face] http://127.0.0.1:{args.puerto} motor={estado['motor']} "
        f"detector={estado['detector']} entrenado={estado['entrenado']} "
        f"personas={estado['personas']} muestras={estado['muestras']} "
        f"carpeta={os.path.abspath(args.datos)}"
    )
    try:
        servidor.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        servidor.server_close()


if __name__ == "__main__":
    main()
