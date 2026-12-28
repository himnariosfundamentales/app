#!/usr/bin/env python3
"""Genera el versiones.json de un himnario: la huella y el tamaño de cada hoja.

La app lo compara con lo que tiene guardado para saber qué hojas cambiaron.
Cada himnario tiene el suyo (assets/himnarios/<himnario>/versiones.json) y
GitHub Actions lo regenera en cada publicación (ver .github/workflows/deploy.yml),
así que no hay que editarlo a mano: basta con reemplazar la imagen.
Solo cuentan las hojas ("34-1", o "2-2_3-1" si la hoja trae dos himnos); la portada no.
Lo del reproductor va aparte, en "escuchar": las partituras ("mya/34"), que son las mismas para
todas las afinaciones de un himnario y están en la carpeta sin afinación, y los sonidos
("sonidos/piano/C4"), que son los mismos para todos los himnarios que se pueden escuchar.

Uso: python3 tool/generar_versiones.py <carpeta_del_himnario> <archivo_salida>
Ej.: python3 tool/generar_versiones.py assets/himnarios/ministerio assets/himnarios/ministerio/versiones.json
"""
import hashlib
import json
import re
import sys
from pathlib import Path

carpeta, salida = Path(sys.argv[1]), Path(sys.argv[2])
archivos = {}
HOJA = re.compile(r'^\d+-\d+(?:_\d+-\d+)*$')
for imagen in sorted(carpeta.glob('*.webp')):
    if not HOJA.match(imagen.stem):
        continue
    datos = imagen.read_bytes()
    archivos[imagen.stem] = {
        'hash': hashlib.sha256(datos).hexdigest()[:12],
        'bytes': len(datos),
    }
if not archivos:
    sys.exit(f'No se encontraron imágenes .webp en {carpeta}')

escuchar = {f'mya/{partitura.stem}': partitura
            for partitura in sorted((carpeta.parent / carpeta.name.split('_')[0] / 'mya').glob('*.mya'))}
if escuchar:
    for sonido in sorted((carpeta.parent.parent / 'sonidos').glob('*/*.mp3')):
        escuchar[f'sonidos/{sonido.parent.name}/{sonido.stem}'] = sonido
for clave, archivo in escuchar.items():
    datos = archivo.read_bytes()
    escuchar[clave] = {
        'hash': hashlib.sha256(datos).hexdigest()[:12],
        'bytes': len(datos),
    }

publicado = {'archivos': archivos}
if escuchar:
    publicado['escuchar'] = escuchar
version = hashlib.sha256(json.dumps(publicado if escuchar else archivos, sort_keys=True).encode()).hexdigest()[:12]
salida.write_text(json.dumps({'version': version, **publicado},
                             sort_keys=True, separators=(',', ':')))
print(f'{salida}: {len(archivos)} hojas, {len(escuchar)} para escuchar, versión {version}')
