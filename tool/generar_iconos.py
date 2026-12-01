"""Genera los íconos de la app (Android, iOS y web) desde el logo.

Uso (desde la raíz del proyecto):
    python3 tool/generar_iconos.py

Toma assets/images/streamtunes_logo.jpg (2048x2048), recorta el símbolo
(la onda que se vuelve "play") sin el texto, que en un ícono de 48 px no se
lee, separa los trazos naranjas del fondo con textura y los centra sobre el
fondo liso de la app. Necesita Pillow.
"""

from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
LOGO = RAIZ / "assets/images/streamtunes_logo.jpg"

# Fondo de la app (colorFondo en lib/theme/colores.dart).
FONDO = (0x18, 0x18, 0x18)

# Recuadro del símbolo dentro del logo de 2048 px (izq, arriba, der, abajo).
RECORTE_SIMBOLO = (340, 380, 1720, 1380)

# Cuánto del lado del ícono ocupa el símbolo. El maskable de la web deja más
# margen porque el sistema lo recorta en círculo.
PROPORCION = 0.78
PROPORCION_MASKABLE = 0.62

# Ícono adaptativo de Android 8+: el sistema recorta el primer plano (108 dp)
# con la forma del launcher y solo garantiza visible el círculo central de
# 66 dp. El símbolo, que es ancho, entra en ese círculo con 0.5 del lado.
PROPORCION_ADAPTATIVO = 0.5
ANDROID_ADAPTATIVO = {
    "drawable-mdpi": 108,
    "drawable-hdpi": 162,
    "drawable-xhdpi": 216,
    "drawable-xxhdpi": 324,
    "drawable-xxxhdpi": 432,
}

ICONO_ADAPTATIVO_XML = """<?xml version="1.0" encoding="utf-8"?>
<!-- Generado por tool/generar_iconos.py. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
</adaptive-icon>
"""

COLOR_FONDO_XML = """<?xml version="1.0" encoding="utf-8"?>
<!-- Generado por tool/generar_iconos.py (colorFondo de la app). -->
<resources>
    <color name="ic_launcher_background">#181818</color>
</resources>
"""

ANDROID = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}

IOS = {
    "Icon-App-20x20@1x.png": 20,
    "Icon-App-20x20@2x.png": 40,
    "Icon-App-20x20@3x.png": 60,
    "Icon-App-29x29@1x.png": 29,
    "Icon-App-29x29@2x.png": 58,
    "Icon-App-29x29@3x.png": 87,
    "Icon-App-40x40@1x.png": 40,
    "Icon-App-40x40@2x.png": 80,
    "Icon-App-40x40@3x.png": 120,
    "Icon-App-60x60@2x.png": 120,
    "Icon-App-60x60@3x.png": 180,
    "Icon-App-76x76@1x.png": 76,
    "Icon-App-76x76@2x.png": 152,
    "Icon-App-83.5x83.5@2x.png": 167,
    "Icon-App-1024x1024@1x.png": 1024,
}


def extraer_simbolo() -> Image.Image:
    """El símbolo naranja con fondo transparente (RGBA), recortado justo."""
    logo = Image.open(LOGO).convert("RGB").crop(RECORTE_SIMBOLO)
    r, g, b = logo.split()
    # Naranja: rojo alto y bastante más rojo que azul. El fondo es gris oscuro.
    datos = [
        255 if (pr > 110 and pr - pb > 60) else 0
        for pr, pb in zip(r.tobytes(), b.tobytes())
    ]
    mascara = Image.new("L", logo.size)
    mascara.putdata(datos)
    simbolo = logo.convert("RGBA")
    simbolo.putalpha(mascara)
    return simbolo.crop(mascara.getbbox())


def icono(lado: int, simbolo: Image.Image, proporcion: float) -> Image.Image:
    """El símbolo centrado sobre el fondo, en un cuadrado de [lado] px.

    Sin canal alfa: App Store rechaza íconos con transparencia.
    """
    base = 1024
    lienzo = Image.new("RGB", (base, base), FONDO)
    ancho_max = int(base * proporcion)
    escala = ancho_max / max(simbolo.size)
    tam = (round(simbolo.width * escala), round(simbolo.height * escala))
    chico = simbolo.resize(tam, Image.LANCZOS)
    lienzo.paste(chico, ((base - tam[0]) // 2, (base - tam[1]) // 2), chico)
    return lienzo.resize((lado, lado), Image.LANCZOS)


def primer_plano(lado: int, simbolo: Image.Image) -> Image.Image:
    """El símbolo centrado sobre transparente (capa de adelante del ícono
    adaptativo; el fondo lo pone el color de ic_launcher_background)."""
    base = 1024
    lienzo = Image.new("RGBA", (base, base), (0, 0, 0, 0))
    ancho_max = int(base * PROPORCION_ADAPTATIVO)
    escala = ancho_max / max(simbolo.size)
    tam = (round(simbolo.width * escala), round(simbolo.height * escala))
    chico = simbolo.resize(tam, Image.LANCZOS)
    lienzo.paste(chico, ((base - tam[0]) // 2, (base - tam[1]) // 2), chico)
    return lienzo.resize((lado, lado), Image.LANCZOS)


def main() -> None:
    simbolo = extraer_simbolo()

    res = RAIZ / "android/app/src/main/res"
    for carpeta, lado in ANDROID.items():
        icono(lado, simbolo, PROPORCION).save(res / carpeta / "ic_launcher.png")
    for carpeta, lado in ANDROID_ADAPTATIVO.items():
        (res / carpeta).mkdir(exist_ok=True)
        primer_plano(lado, simbolo).save(res / carpeta / "ic_launcher_foreground.png")
    (res / "mipmap-anydpi-v26").mkdir(exist_ok=True)
    (res / "mipmap-anydpi-v26/ic_launcher.xml").write_text(ICONO_ADAPTATIVO_XML)
    (res / "values/ic_launcher_background.xml").write_text(COLOR_FONDO_XML)

    ios = RAIZ / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for nombre, lado in IOS.items():
        icono(lado, simbolo, PROPORCION).save(ios / nombre)

    web = RAIZ / "web"
    for lado in (192, 512):
        icono(lado, simbolo, PROPORCION).save(web / f"icons/Icon-{lado}.png")
        icono(lado, simbolo, PROPORCION_MASKABLE).save(
            web / f"icons/Icon-maskable-{lado}.png"
        )
    icono(32, simbolo, PROPORCION).save(web / "favicon.png")
    print("Íconos generados.")


if __name__ == "__main__":
    main()
