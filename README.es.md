<img alt="HealthMore" src="docs/branding/icon-readme.png" width="96" height="96">

# HealthMore - Salud al completo

[简体中文](README.md) · [繁體中文](README.zh-Hant.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Italiano](README.it.md)

<!-- distribution-links:start -->
**Descarga gratuita**

<a href="https://apps.apple.com/app/id6853467463"><img src="assets/badges/app-store-es.svg" alt="Descargar en el App Store" width="120" height="40"></a> <a href="https://play.google.com/store/apps/details?id=com.ct106.healthmore"><img src="assets/badges/google-play-es.png" alt="Disponible en Google Play" width="135" height="40"></a> <a href="https://healthmore.ct106.com/download/healthmore.apk?v=9"><img src="assets/badges/android-apk.svg" alt="Descargar APK de Android" width="135" height="40"></a>

App Store en revisión · Google Play aún no disponible
<!-- distribution-links:end -->

**La versión 1.0 se está preparando para su lanzamiento; la disponibilidad en tiendas depende de la revisión. La app funciona sin conexión, no recopila estadísticas de uso y no carga registros de salud.**

HealthMore no recopila estadísticas de uso ni envía registros de salud o identificadores del dispositivo a servidores. Las versiones para iOS y Google Play no realizan solicitudes de red. Solo cuando pulsas expresamente Buscar actualizaciones en el APK directo de Android, la app realiza una solicitud GET por HTTPS a https://healthmore.ct106.com/download/update_android.json que obtiene únicamente información de la versión. Los registros de conexión habituales del servidor pueden contener tu dirección IP y agente de usuario. No hay actividad de red en segundo plano. Al elegir descargar una nueva versión, se abre el navegador del sistema.

Actualiza las versiones de iOS y Google Play mediante sus respectivas tiendas. En el APK directo de Android, puedes comprobar manualmente si hay actualizaciones en Ajustes; al seleccionar una descarga, se abre el navegador del sistema. La comprobación solo recupera información de la versión. Las claves de firma del APK pueden variar según el canal de distribución; sigue actualizando mediante el canal original. No desinstales la app para cambiar de canal, pues podrías perder tus registros locales. Haz primero una copia cifrada.

El APK 1.0 (compilación 9) del sitio web incluye 100 indicadores complementarios. Para los indicadores del sistema compatibles, elige expresamente guardar una nueva medición en Salud de Apple o Health Connect y concede el permiso de escritura para ese tipo cuando lo solicite el sistema. El proveedor guarda el nuevo registro sin duplicarlo en la base de datos de la app. Edita o elimina registros existentes del sistema desde la app de salud de origen. Los tipos de registros estructurados compatibles requieren permiso de lectura independiente y se consultan en el dispositivo. No hay escrituras automáticas ni transmisión por red.

Completa tu registro de salud. Registra manualmente ácido úrico, creatinina, marcadores hepáticos y lípidos en sangre de tus análisis. Conecta opcionalmente Salud de Apple o Health Connect para consultar las mediciones existentes compatibles junto a tus propios registros y su evolución a largo plazo.

## Diseñado para los resultados de análisis y revisiones de salud

- **100 indicadores complementarios de laboratorio** — Explora 14 categorías, como hemograma, función hepática y renal, lípidos e inflamación. Busca por nombre o abreviatura, crea indicadores personalizados y activa la salud del sistema para ver los indicadores compatibles de tu plataforma.
- **Conecta tu app de salud** — Los datos de salud del sistema están desactivados de forma predeterminada. Puedes conectar Salud de Apple en iOS o iPadOS, o Health Connect en Android, autorizar los indicadores compatibles y consultar las mediciones existentes junto a tus registros manuales.
- **Historial y tendencias** — Consulta los gráficos diarios, semanales, mensuales, semestrales y anuales. Revisa y edita tus registros originales.
- **Tus datos siguen siendo tuyos** — No necesitas una cuenta. Guarda los registros localmente, exporta una copia cifrada y combínala manualmente en otro dispositivo. La app se puede utilizar sin conexión y no envía estadísticas de uso. Activa el bloqueo de la app en Ajustes para proteger el acceso a tus registros.
- **Espacio dedicado a exportar** — Crea informes de salud en PDF, documentos Markdown de análisis, archivos CSV, XLSX, JSON o tarjetas PNG por fecha, indicador y fuente; todo en tu dispositivo.
- **Recordatorios de registro y notificaciones** — Configura varios recordatorios locales por indicador, de una sola vez o con horarios personalizados diarios, semanales o mensuales. Toca una notificación para abrir la pantalla de registro del indicador. Pausa, activa, edita o elimina los recordatorios; no se necesita conexión a internet.

Solo para registro personal. No ofrece diagnóstico médico ni recomendaciones de tratamiento.

## Recordatorios de registro y notificaciones

Añade un recordatorio en el detalle de un indicador, elige la fecha y la hora y selecciona una vez, todos los días o cada N días, cada semana o cada N semanas (elige los días de la semana), o cada mes o cada N meses (elige el día del mes). Los recordatorios repetitivos pueden tener una fecha final opcional. Activa, pausa, edita o elimina cada recordatorio; al tocar su notificación se abre la pantalla de registro del indicador. Los recordatorios se programan en el dispositivo sin enviar datos de salud. iOS solo puede programar un número limitado de notificaciones próximas para las frecuencias que no admite de forma nativa; abre la app periódicamente para programar las siguientes. En Android, la entrega y la puntualidad dependen de los permisos de notificaciones y alarmas exactas y de las restricciones del sistema.

## Desarrollo y compilación

- iOS / iPadOS 17+: abre `ios/HealthMore.xcodeproj` en Xcode; selecciona HealthMore y un simulador de iPhone o iPad.
- Android 10+: abre `android/` en Android Studio. Se requieren JDK 17 y Android SDK 36.

```sh
cd android
./gradlew assembleDebug
```

## Pruebas y convenciones de datos

Las mediciones conservan el valor y la unidad originales; el valor canónico es el original multiplicado por el factor de conversión. La importación combina registros sin sobrescribirlos; no se admite la sincronización automática.

```sh
swift scripts/generate.swift
python3 scripts/test_catalog.py
python3 scripts/test_localizations.py
python3 scripts/build_healthmore_site.py
python3 scripts/test_website.py
```

- [Copias cifradas y formato de intercambio (documentación en chino)](docs/transfer.md)
- [Requisitos y verificación de interfaz (documentación en chino)](docs/ui-review.md) · [docs/requirements.md](docs/requirements.md)
- [Website](es/index.html) · [Guía](es/guide/index.html) · [Privacidad](es/privacy/index.html) · [Ayuda](es/support/index.html)

## Widgets y accesos directos

Cada widget muestra un indicador. En iOS, mantén pulsado el widget y selecciona Editar widget. En Android, selecciona el indicador al añadirlo. Añade otro widget para cada indicador adicional. Toca un valor para ver el detalle o el signo + para registrar una medición. En Android, mantén pulsado el icono de la app. En iOS, busca HealthMore en Atajos para guardar o consultar registros locales. En iOS, Registro rápido recibe un indicador y un valor, y guarda una nueva medición en el momento actual sin abrir la app. Usa tu unidad preferida de forma predeterminada. Utiliza Guardar medición para especificar una hora.

Al añadir un widget, otras personas pueden ver el nombre del indicador seleccionado, las mediciones locales y sus horas. Los widgets pueden mostrar mediciones autorizadas de salud del sistema mediante una vista previa limitada en el dispositivo, sin copiarlas nunca a la base de datos de registros locales. El bloqueo de la app desactiva la visualización y bloquea las lecturas y escrituras de Atajos. Comprueba cómo utilizan los resultados las acciones posteriores de Atajos.
