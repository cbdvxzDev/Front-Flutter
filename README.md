# Royal Airlines

Aplicación móvil Flutter para la gestión y reserva de vuelos. El proyecto
integra una experiencia de pasajero, una API REST con Spring Boot y un módulo
de minería de datos.

**Repositorio:** https://github.com/cbdvxzDev/Front-Flutter  
**Rama principal:** `main`

## Arquitectura del proyecto

```text
Flutter  -- HTTP/REST -->  Spring Boot  -- bajo demanda -->  Python
   |                         |
   |                         v
   |                    MongoDB
   |               (localhost:27017)
   v
Backend: localhost:8080
```

- **Flutter:** interfaz móvil, navegación, validación y consumo de API.
  Siempre consume la API real; no existe modo mock dentro de la app.
- **Spring Boot:** API principal en `http://localhost:8080`, autenticación,
  reservas y conexión con la base de datos.
- **Python:** procesamiento de minería de datos solicitado por Spring Boot
  cuando se necesitan resultados agregados.
- **MongoDB:** persistencia de usuarios, reservas y datos de operación,
  en `localhost:27017`. Solo Spring Boot se conecta a MongoDB.

Flutter no llama a Python ni a MongoDB directamente. Toda la comunicación
de la aplicación se realiza con los endpoints REST de Spring Boot.

## Funcionalidades

| Módulo | Función |
| --- | --- |
| Autenticación | Registro, inicio de sesión, sesión segura, recuperación y cambio de contraseña. Login con Google y Apple. |
| Inicio | Selección de origen/destino, promociones y destinos destacados. |
| Vuelos | Búsqueda, filtros, comparación de tarifas y señales predictivas. |
| Reserva | Selección de tarifa, asientos, equipaje, extras, pasajeros y pago. |
| Mis reservas | Historial y detalle de las reservas del pasajero. |
| Para ti | Perfil de viajero basado en el historial personal y comparación con la comunidad. |
| Perfil | Información de la cuenta y acceso a sus reservas. |

Todas las cuentas usan la misma experiencia de pasajero: no hay roles ni
pantallas administrativas. La autenticación es con correo y contraseña,
o mediante Google/Apple Sign-In (verificado por el backend).

## Minería de datos

La aplicación incluye dos resultados predictivos visibles:

1. **Perfil de viajero:** clasifica el historial personal en un arquetipo:
   Recién llegado, Cazador de ofertas, Explorador, Viajero frecuente o
   Viajero premium.
2. **Señales de búsqueda:** muestran probabilidad de ocupación, posible
   tendencia de precio y la mejor opción entre los vuelos encontrados.

El perfil se calcula localmente con un clustering explicable de
**centroide más cercano**. Usa cantidad de viajes, diversidad de destinos,
elección de tarifa económica y elección de tarifa premium.

La comparación con la comunidad se obtiene mediante:

```text
Flutter -> GET /v1/insights/community -> Spring Boot -> Python
```

Esto permite que Python procese datos agregados bajo demanda, sin mantener un
proceso de análisis activo permanentemente.

## API REST

El contrato completo para el backend está en
[docs/api-contract.md](docs/api-contract.md).

| Área | Endpoints principales |
| --- | --- |
| Autenticación | `POST /auth/register`, `POST /auth/login`, `GET /auth/me`, `POST /auth/forgot-password`, `POST /auth/google`, `POST /auth/apple` |
| Inicio | `GET /airports`, `GET /promotions`, `GET /destinations` |
| Vuelos | `GET /flights/search`, `GET /flights/{flightId}` |
| Reserva y pago | `POST /bookings`, `POST /payments/confirm` |
| Historial | `GET /reservations`, `GET /reservations/{reservationId}` |
| Minería de datos | `GET /insights/community` |

Las rutas protegidas reciben el encabezado:

```text
Authorization: Bearer <token>
```

La URL por defecto es `http://localhost:8080/v1`, la correcta cuando
Spring Boot corre en la misma máquina que Flutter (Windows/Linux/macOS o
web). Para otros escenarios se puede cambiar sin tocar código:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

(`10.0.2.2` solo aplica al emulador Android.) La guía detallada está en
[docs/connection-guide.md](docs/connection-guide.md).

## Estructura

```text
lib/
  core/          configuración, red, tema y utilidades
  features/      módulos de la aplicación
  models/        modelos y conversión JSON
  services/      servicios REST
  shared/        widgets reutilizables
docs/
  api-contract.md
  connection-guide.md
tools/
  README.md                guía completa del Mock Server
  mock-backend.js          servidor de prueba (Node, sin dependencias)
  verify_real_integration.dart
  data/                    datos del Mock Server (NO son assets de Flutter)
```

La secuencia de datos es:

```text
screen/widget -> controller -> repository -> service -> ApiClient
```

No se realizan llamadas HTTP directamente desde las pantallas.

## Ejecutar el proyecto

1. Arrancar Spring Boot en `http://localhost:8080` (y MongoDB en
   `localhost:27017`).
2. Correr Flutter:

```powershell
flutter pub get
flutter run
```

Si el backend no está corriendo, la app muestra mensajes de error claros
en cada pantalla que dependa de la red (no se rompe), y vuelve a
funcionar en cuanto el backend responde.

### Validación

```powershell
flutter analyze   # 0 issues
flutter test      # 97 tests passing
flutter build apk --debug
```

### Mock Server (solo para verificar el contrato sin Spring Boot)

`tools/mock-backend.js` es un servidor Node sin dependencias que
implementa los 18 endpoints de
[`docs/api-contract.md`](docs/api-contract.md). NO es parte de la app:
sirve para que el equipo de Flutter pueda validar sus peticiones y
parsers contra un doble del backend mientras Spring Boot se desarrolla.

```powershell
# Terminal 1: levantar el Mock Server (puerto 8080)
node tools/mock-backend.js

# Terminal 2: correr Flutter contra ese servidor
flutter run

# Opcional: verificar todos los parsers con peticiones HTTP reales
dart run tools/verify_real_integration.dart
```

Guía completa (requisitos, URLs, datos, limitaciones):
[`tools/README.md`](tools/README.md).

## Seguridad y persistencia

- El token de sesión se almacena con `flutter_secure_storage`.
- La sesión expira automáticamente después de siete días.
- Al arrancar, la sesión guardada se valida contra `GET /auth/me`; si el
  backend responde 401 se cierra la sesión, y si el backend está caído
  se conserva la sesión local.
- Las reservas se guardan localmente por usuario y se conservan al cerrar
  sesión o reiniciar la aplicación (la fuente de verdad es el backend).
- El pago es académico y simulado en el backend: no se almacena número
  completo de tarjeta ni CVV.

## Changelog reciente

### v1.1.0 — Limpieza y correcciones (2026-10-20)

**Correcciones:**
- Historial de reservas se sincroniza correctamente al iniciar sesión
  desde modo invitado (antes solo cargaba al arrancar la app).
- Los errores de pago (`PaymentException`, `ApiException`) muestran su
  mensaje real al usuario (antes se reemplazaba por un genérico).
- Promociones inactivas (`active: false`) se filtran del slider de Home.
- `GET /flights/search` envía `returnDate` y `passengers` al backend.
- `POST /bookings` envía `birthDate` en formato `yyyy-MM-dd` y `extras`.

**Limpieza de código muerto:**
- Eliminados: `BookingScreen`, `BookingController`, `success_view.dart`,
  `checkout_button.dart`, `ApiContractNotes`, `AppEnvironment`,
  `app_assets.dart`, `payment_service.dart`.
- Eliminados parámetros `userId` innecesarios en `AuthService`.

**Nuevos módulos:**
- Recomendaciones de destinos (`lib/features/recommendations/`).
- Preferencias del viajero (`lib/features/traveler_profile/`).
- Login social con Google y Apple Sign-In.
- Mock server y verificación E2E (`tools/`).

**Documentación:**
- `docs/api-contract.md` completo (18 endpoints, formatos de fecha,
  enums, ejemplos JSON, CORS).
- README actualizado con endpoints, estructura y guía de conexión.

### Historial de commits

```
bb87ea7 Fix bugs, limpieza de código muerto, y documentación completa
1c2e875 Fix: splash screen y arreglo de baggage_selector
7be1369 Fix: overflow en baggage_selector
2fddf07 Primer commit - Royal Airlines app
```
