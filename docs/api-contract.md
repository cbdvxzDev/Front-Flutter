# Contrato de API de Royal Airlines

Este documento es el acuerdo entre Flutter y backend para el proyecto
universitario. La app usa JSON y todas las rutas parten de:

`{BASE_URL}/v1`

La URL por defecto del backend (Spring Boot) es
`http://localhost:8080`, así que la base completa queda
`http://localhost:8080/v1`. Flutter SIEMPRE consume la API real: no
existe modo mock en la app.

> ¿Dudas sobre qué URL usar (localhost, IP del emulador, puerto) o
> cómo probar un endpoint sin depender de Flutter? Ver
> [connection-guide.md](connection-guide.md), tiene un ejemplo real con
> `curl` para `/auth/login`.

## Resumen rapido de endpoints (orden sugerido de implementacion)

| # | Metodo | Ruta | Requiere token | Notas |
|---|--------|------|:---:|-------|
| 1 | POST | `/auth/register` | No | Crea usuario y ya devuelve token |
| 2 | POST | `/auth/login` | No | |
| 3 | GET | `/auth/me` | Si | |
| 4 | PUT | `/auth/me` | Si | Editar perfil |
| 5 | POST | `/auth/change-password` | Si | |
| 6 | POST | `/auth/forgot-password` | No | Instrucciones de recuperación por correo |
| 7 | POST | `/auth/google` | No | Login con Google (envía JWT de Google) |
| 8 | POST | `/auth/apple` | No | Login con Apple (envía JWT de Apple) |
| 9 | GET | `/airports` | No | |
| 10 | GET | `/promotions` | No | |
| 11 | GET | `/destinations` | No | |
| 12 | GET | `/flights/search` | No | Query params, ver seccion Vuelos |
| 13 | GET | `/flights/{flightId}` | No | |
| 14 | POST | `/bookings` | Si | Campo de monto: `totalPrice` |
| 15 | POST | `/payments/confirm` | Si | Campo de monto: `amount` (distinto al anterior) |
| 16 | GET | `/reservations` | Si | Filtra por el usuario del token, NO por query param |
| 17 | GET | `/reservations/{reservationId}` | Si ||
| 18 | GET | `/insights/community` | Si |Comparación agregada del usuario vs. la comunidad. Pendiente de definir formato final con Python |

Todas las rutas con "Requiere token" esperan el header
`Authorization: Bearer <token>` con el `token` recibido en login/registro.

> **CORS (solo si usan Flutter Web):** el navegador bloquea peticiones
> cross-origin. Si la app corre en Chrome/Edge, Spring Boot debe
> permitir el origen (p. ej. `@CrossOrigin(origins = "*")` o un
> `CorsFilter` global). No afecta a escritorio, emulador ni teléfono.

## Reglas generales

- `Content-Type: application/json`
- `Accept: application/json`
- Las rutas protegidas reciben `Authorization: Bearer <token>`.
- Las fechas se envian en formato ISO 8601; los campos de fecha SIMPLE
  (sin hora), como `birthDate` de pasajeros y los query params de
  búsqueda de vuelos, usan `yyyy-MM-dd` (ej. `1995-06-15`).
- Los precios se envian como numero en COP, sin separadores.
- `travelClass` (dentro de cada tarifa/fares) usa los nombres exactos
  de este enum: `"economy"`, `"premiumEconomy"`, `"business"`,
  `"first"`.
- El campo `flight` de una reserva incluye SIEMPRE `fares` (plural,
  lista de tarifas del vuelo). El `fare` a nivel de reserva (singular)
  es la tarifa que el pasajero eligió.
- Respuesta exitosa:

```json
{
  "success": true,
  "message": "Operation completed",
  "data": {}
}
```

- Respuesta con error:

```json
{
  "success": false,
  "message": "Descripcion del error",
  "errors": {}
}
```

> Si el backend responde HTTP 2xx con `success: false`, Flutter lo
> trata como error y muestra `message` — úselo para errores de negocio
> (ej. credenciales inválidas en un 200).

## Autenticacion

### `POST /auth/register`

Request:

```json
{
  "fullName": "Nombre del usuario",
  "email": "usuario@example.com",
  "password": "123456"
}
```

Response `201`:

```json
{
  "success": true,
  "message": "User created",
  "data": {
    "token": "jwt-token",
    "user": {
      "id": "user-id",
      "fullName": "Nombre del usuario",
      "email": "usuario@example.com"
    }
  }
}
```

> El objeto `user` ya no incluye ningún campo de rol: la app no
> distingue cuentas de administrador, todas las cuentas autenticadas
> son pasajeros con exactamente las mismas pantallas y permisos.

### `POST /auth/login`

Request:

```json
{
  "email": "demo@royalairlines.com",
  "password": "Demo2026!"
}
```

Response `200`: misma estructura de registro.

### `GET /auth/me`

Devuelve el usuario autenticado. Requiere token.

### `PUT /auth/me`

Actualiza el nombre y correo del usuario autenticado. Requiere token.

Request:

```json
{
  "fullName": "Nombre actualizado",
  "email": "usuario@example.com"
}
```

### `POST /auth/change-password`

Cambia la contraseña del usuario autenticado. Requiere token.

Request:

```json
{
  "currentPassword": "123456",
  "newPassword": "654321"
}
```

### `POST /auth/forgot-password`

Pide enviar instrucciones de recuperación de contraseña a un correo.
NO requiere token. El backend DEBE responder siempre con éxito aunque
el correo no exista (para no filtrar qué correos están registrados);
el envío real del correo puede quedar simulado en el backend.

Request:

```json
{
  "email": "usuario@example.com"
}
```

Response `200`:

```json
{
  "success": true,
  "message": "Si el correo existe, recibirás instrucciones"
}
```

### `POST /auth/google`

Login con Google. NO requiere token. La app abre el diálogo nativo de
Google (`google_sign_in`), obtiene un `idToken` (JWT) y lo envía aquí.
El backend DEBE verificar la firma del JWT con las llaves públicas de
Google antes de aceptarlo, y luego crear o encontrar al usuario por el
`sub`/`email` que trae el token.

Request:

```json
{
  "identityToken": "jwt_emitido_por_google"
}
```

Response `200`: misma estructura que `/auth/login` (`token` + `user`).

### `POST /auth/apple`

Login con Apple. NO requiere token. Mismo flujo que Google pero con el
`identityToken` que produce `sign_in_with_apple`. Apple solo envía el
nombre completo la PRIMERA vez que el usuario autoriza la app, por eso
`fullName` es opcional.

Request:

```json
{
  "identityToken": "jwt_emitido_por_apple",
  "fullName": "Ada Lovelace"
}
```

Response `200`: misma estructura que `/auth/login`.

## Home

### `GET /airports`

Response `data`:

```json
[
  {
    "code": "BOG",
    "city": "Bogota",
    "country": "Colombia",
    "airportName": "El Dorado"
  }
]
```

### `GET /promotions`

Response `data`:

```json
[
  {
    "id": "promo_001",
    "title": "Cartagena desde",
    "subtitle": "Fin de semana con tarifas especiales",
    "discountLabel": "Desde COP 245000",
    "origin": "BOG",
    "destination": "CTG",
    "active": true
  }
]
```

### `GET /destinations`

Devuelve destinos populares usando el mismo formato de aeropuerto.

## Vuelos

### `GET /flights/search`

Query parameters:

`origin=BOG&destination=CTG&departureDate=2026-09-01&returnDate=2026-09-05&passengers=2`

- `departureDate` y `returnDate` (opcional, solo ida y vuelta):
  formato `yyyy-MM-dd`.
- `passengers`: total de pasajeros (adultos + niños + infantes).

Cada vuelo debe incluir `id`, `airline`, `flightNumber`, `aircraft`,
`origin` (objeto aeropuerto), `destination` (objeto aeropuerto),
`departureTime`, `arrivalTime`, `stops` y `fares` (lista). Cada tarifa
incluye `travelClass` (nombre de enum, ver Reglas generales),
`tierName`, `price`, `seatsAvailable` y `benefits`.

### `GET /flights/{flightId}`

Devuelve el detalle de un vuelo y sus tarifas disponibles.

## Reservas y pago simulado

### `POST /bookings`

Request:

```json
{
  "flightId": "FL_1001",
  "passengers": [
    {
      "fullName": "Nombre del pasajero",
      "documentNumber": "12345678",
      "birthDate": "1995-06-15"
    }
  ],
  "fareType": "economy",
  "seats": ["12A", "12B"],
  "extras": {
    "selectedSeats": [
      { "seatCode": "12A", "category": "estandar", "price": 46000 },
      { "seatCode": "12B", "category": "estandar", "price": 46000 }
    ],
    "baggage": { "option": "extra10kg", "price": 15000 },
    "services": [
      { "name": "travelInsurance", "price": 25000 },
      { "name": "priorityBoarding", "price": 18000 }
    ]
  }
}
```

- `passengers[].birthDate`: formato `yyyy-MM-dd` (sin hora).
- `fareType`: nombre de enum de `travelClass` (`"economy"`,
  `"premiumEconomy"`, ...).
- `extras` (opcional): desglose de cargos adicionales que la app ya
  cobró al usuario en la UI (cargo por asiento, equipaje, seguro,
  embarque prioritario). El backend DEBE usarlo para calcular el
  `totalPrice` definitivo de la reserva:

```
totalPrice = (precio de la tarifa × número de pasajeros)
           + suma de extras.selectedSeats[].price
           + extras.baggage.price
           + suma de extras.services[].price
```

Response `201`:

```json
{
  "success": true,
  "data": {
    "bookingId": "BK_1001",
    "status": "pending_payment",
    "totalPrice": 627000
  }
}
```

> El `totalPrice` de esta respuesta es el monto AUTORITATIVO: el
> frontend lo reutiliza como `amount` de `POST /payments/confirm`. No
> calcule un total distinto al desglose enviado.

### `POST /payments/confirm`

Es un pago simulado para la presentacion. Nunca se debe guardar el numero
completo ni el CVV.

**Importante:** el campo del monto se llama `amount` (no `totalPrice`),
para diferenciarlo del `totalPrice` que sí usa `POST /bookings`. Son dos
endpoints distintos con nombres de campo distintos a propósito. El valor
de `amount` DEBE ser igual al `totalPrice` devuelto por
`POST /bookings`.

Request:

```json
{
  "bookingId": "BK_1001",
  "paymentMethod": "card",
  "cardHolderName": "Titular de la tarjeta",
  "cardLastFour": "4242",
  "expiry": "12/29",
  "amount": 627000,
  "currency": "COP"
}
```

Response aprobada:

```json
{
  "success": true,
  "data": {
    "paymentId": "PAY_1001",
    "status": "approved",
    "reservationId": "RSV_1001",
    "confirmationCode": "ROYAL7A2"
  }
}
```

### `GET /reservations`

Lista las reservas del usuario autenticado, identificado por el token
(`Authorization`) — **no** recibe `userId` como query param. Puede
aceptar `status` como filtro opcional.

Response `data`: lista de reservas con esta forma (la parsea
`ReservationService`/`ReservationModel` de Flutter):

```json
[
  {
    "id": "RSV_1001",
    "confirmationCode": "ROYAL7A2",
    "flight": {
      "id": "FL_1001",
      "airline": "Royal Airlines",
      "flightNumber": "RA 1001",
      "aircraft": "Boeing 737-800",
      "origin": {
        "code": "BOG",
        "city": "Bogota",
        "country": "Colombia",
        "airportName": "El Dorado"
      },
      "destination": {
        "code": "CTG",
        "city": "Cartagena",
        "country": "Colombia",
        "airportName": "Rafael Nunez"
      },
      "departureTime": "2026-09-01T08:00:00",
      "arrivalTime": "2026-09-01T09:30:00",
      "stops": 0,
      "fares": [
        {
          "travelClass": "economy",
          "tierName": "Basic",
          "price": 260000,
          "seatsAvailable": 12,
          "benefits": ["Equipaje de mano 10 kg"]
        }
      ]
    },
    "fare": {
      "travelClass": "economy",
      "tierName": "Basic",
      "price": 260000,
      "seatsAvailable": 12,
      "benefits": ["Equipaje de mano 10 kg"]
    },
    "seats": ["12A", "12B"],
    "passengers": [
      {
        "fullName": "Nombre del pasajero",
        "documentNumber": "12345678",
        "birthDate": "1995-06-15"
      }
    ],
    "payment": {
      "cardHolderName": "Titular de la tarjeta",
      "maskedCardNumber": "•••• •••• •••• 4242",
      "expiry": "12/29"
    },
    "totalPrice": 627000,
    "bookedAt": "2026-08-20T14:30:00"
  }
]
```

Notas importantes:

- `flight.fares` (plural): lista de tarifas del vuelo — el MISMO shape
  que `GET /flights/search`. No hace falta mandar `fare` (singular)
  dentro de `flight`.
- `fare` (singular, a nivel reserva): la tarifa que el pasajero eligió.
- `payment.maskedCardNumber`: solo los últimos 4 dígitos enmascarados;
  nunca el número completo.

### `GET /reservations/{reservationId}`

Devuelve el detalle de una reserva confirmada con la MISMA forma de
`GET /reservations`, pero `data` es un único objeto reserva (no lista).

### `GET /insights/community` (pendiente de definir con el equipo)

**Es la unica parte remota del modulo "Tu Perfil de Viajero".** El
arquetipo del usuario (Cazador de Ofertas, Explorador, Viajero Frecuente,
etc.) se calcula 100% localmente en Flutter con un algoritmo de
clustering (nearest-centroid) sobre el historial de reservas que YA vive
en memoria tras el login — no necesita red ni backend. Esta ruta solo
sirve para la SEGUNDA parte de la pantalla: comparar al usuario contra el
resto de la comunidad, dato que Flutter no puede calcular por si solo
porque requiere agregados de todos los usuarios.

No existen cuentas de administrador ni una vista distinta por rol —
cualquier cuenta autenticada consulta esta misma ruta y recibe la misma
comparacion agregada (promedios globales, no datos de otros usuarios en
particular).

Resumen de mineria de datos que Spring Boot arma consultando internamente
al servicio de Python **bajo demanda** (no corre 24/7, se calcula solo
cuando se solicita). Flutter nunca llama a Python directamente, solo
consume esta ruta del backend principal. Exige el header de autorizacion
con el token del usuario.

El formato exacto de campos aun no esta confirmado con el equipo de
Python/Spring Boot; el siguiente JSON es un ejemplo de referencia que
Flutter espera recibir (ver
`lib/features/traveler_profile/repository/traveler_profile_repository.dart`
y `CommunityInsights` en `lib/models/traveler_profile_model.dart`):

- `averageTripsPerUser`: promedio de viajes por usuario en toda la
  comunidad, para comparar contra `totalTrips` del usuario actual.
- `tripsPercentile`: percentil (0.0 a 1.0) en el que queda el usuario
  actual respecto al resto de viajeros.
- `trendingDestinationCity`: ciudad destino que mas esta creciendo en
  reservas dentro de la comunidad esta temporada.

```json
{
  "success": true,
  "data": {
    "averageTripsPerUser": 3.4,
    "tripsPercentile": 0.72,
    "trendingDestinationCity": "Cartagena"
  }
}
```

Cuando el equipo confirme el modelo real (agregados desde base de datos,
calculo periodico en Python, etc.), actualizar este contrato y el parser
en `lib/models/traveler_profile_model.dart` (clase `CommunityInsights`).

## Orden de implementacion recomendado

1. Auth: register, login y me.
2. Airports, promotions y destinations.
3. Flights search y flight detail.
4. Bookings.
5. Payment confirm simulado.
6. Reservations y reservation detail.
7. Forgot-password (recuperación de contraseña).
8. Insights de comunidad (una vez Python/Spring Boot definan el calculo agregado real).

Flutter ya está escrito contra estas rutas: en cuanto Spring Boot
responda con el formato de este contrato en `http://localhost:8080/v1`,
la app funciona sin cambios de código.
