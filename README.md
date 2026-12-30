# Colabs

Aplicación móvil SaaS que conecta usuarios que ofrecen servicios empíricos (carpintero, electricista, gasfitero, etc.) con usuarios que los buscan.

---

## 📊 Progreso del proyecto

**🚀 Lanzamiento objetivo: Finales de enero de 2027**
**🧪 Prueba cerrada de 14 dias: 1 — 20 de enero de 2027 o puede ser antes**

### Backend (NestJS)
![Backend Progress](https://progress-bar.xyz/75/?title=Backend&width=500&color=1E41BC)
`13 de 18 módulos completados`

### Frontend (Flutter)
![Frontend Progress](https://progress-bar.xyz/87/?title=Flutter&width=500&color=017DB0)
`25 de 28 funcionalidades completadas`

### Flujos principales
| Flujo | Estado | Descripción |
|---|---|---|
| Flujo A — Solicitud InDriver | 🟢 Completo | Solicitud + propuestas + finalización + calificación funcionan. Completadas visibles en HEAD 3/4, chat cerrado en solo-lectura |
| Flujo B — Consulta desde post | 🟢 Completo | Usuario consulta desde feed, chat con oferta y aceptación |
| Flujo C — Re-solicitar desde historial | 🟢 Completo | Solicitud directa al mismo colaborador desde el historial, sin radio de 5 km |

---

## Inspiración

| Referente | Elemento adoptado |
|---|---|
| LinkedIn | Perfil profesional del colaborador |
| Facebook Marketplace | Publicación y oferta de servicios |
| Instagram | Feed de posts del colaborador |
| InDriver | Solicitud de servicio por ubicación |

---

## Roles de usuario

- **Demandante** — todo usuario al registrarse. Busca y contrata servicios.
- **Colaborador** — demandante que activa su perfil profesional mediante el botón "Conviértete en colaborador". No hay campo `role` en la base de datos — la existencia de `profile_colab` define el rol.
- **Admin** — equipo interno de Colabs. Tabla separada `admin_users`, nunca se mezcla con `users`.
Un colaborador también puede solicitar servicios de otro colaborador.

---

## Tres flujos principales de servicio

### Flujo A — Solicitud tipo InDriver (fundamental)
1. Usuario abre el mapa y mueve el pin a donde necesita el servicio.
2. Selecciona la ocupación requerida y envía la solicitud.
3. La solicitud llega a los colaboradores disponibles (con su ubicación activa en Redis) en un radio de 5 km que ofrezcan esa ocupación. Todos los colaboradores cercanos reciben todas las solicitudes: no existe un estado "ocupado".
4. Los colaboradores envían propuestas con su precio.
5. El usuario acepta la mejor oferta. El colaborador elegido es el **ganador** y recién entonces ve la dirección exacta.
### Flujo B — Consulta desde un post
1. Usuario ve un post de un colaborador en el feed.
2. Toca "Consultar" y se abre un chat guiado.
3. Coordinan libremente (descripción, fotos, preguntas).
4. El colaborador hace una oferta formal dentro del chat.
5. Al aceptar la oferta, el sistema genera automáticamente un `service_request` en estado `accepted`, sin propuesta: el ganador queda registrado en la conversación del post (`post_id`) aceptada.
### Flujo C — Re-solicitar desde historial (solicitud directa)
1. Cuando un servicio se marca como completado, su tarjeta en el historial tiene el botón "Solicitar de nuevo".
2. Se abre el mapa y luego un formulario con el colaborador y la ocupación ya rellenados; el usuario completa la dirección y la descripción.
3. Se crea un `service_request` directo (con `profile_colab_id`). Llega solo a ese colaborador, a cualquier distancia: el radio de 5 km aplica únicamente al Flujo A.
4. El colaborador lo ve en su bandeja y en una notificación, lo acepta y se abre una conversación.
5. Envía una cotización (precio y descripción); el usuario la acepta y el servicio pasa a `accepted`. Luego sigue iniciar → completar.
---

## Stack técnico

| Capa | Tecnología |
|---|---|
| Frontend móvil | Flutter |
| Manejo de estado | BLoC |
| Backend | NestJS (módulos nativos) sobre Node.js 24 LTS |
| Base de datos principal | PostgreSQL + JSONB + PostGIS |
| Ubicación efímera | Redis (TTL de 2 h configurable, nunca toca PostgreSQL) |
| Almacenamiento de media | Backblaze B2 (API compatible con S3) + URLs prefirmadas |
| Notificaciones push | Firebase Cloud Messaging (`firebase-admin`) |
| Autenticación | Passport.js + JWT |
| Contenedores | Docker + Docker Compose |
| Reverse proxy | Nginx + SSL (Let's Encrypt) |
| Hosting | DigitalOcean Droplet |
| Control de versiones | GitHub (repositorio privado) |

---

## Arquitectura de infraestructura

```
DigitalOcean Droplet (Ubuntu 22.04)
│
└── Docker Compose
     ├── nginx          → reverse proxy, puerto 80/443
     ├── nestjs         → API, puerto 3000 (interno)
     ├── postgresql     → BD, puerto 5432 (interno)
     └── redis          → cache de ubicaciones, puerto 6379 (interno)

Flutter (desarrollo local, fuera de Docker)
   ↕ HTTPS
Nginx → NestJS → PostgreSQL / Redis
              → Backblaze B2 (externo, subida directa desde Flutter vía URL prefirmada)
              → Firebase Cloud Messaging (externo, push a los dispositivos)
```

---

## Requisitos previos

### Si usas WSL2 (recomendado en Linux/Windows)
- WSL2 instalado con Ubuntu 22.04
- Docker Desktop con integración WSL2 activada
- VS Code con extensión Remote - WSL
- Node.js 24+ dentro de WSL2 (el backend corre en el contenedor con Node 24; el Node local solo se usa para las CLIs)
- Yarn instalado globalmente: `npm install -g yarn`
- NestJS CLI: `npm install -g @nestjs/cli`
### Si usas Windows puro
- Docker Desktop for Windows
- Git for Windows
- VS Code
- Node.js 24+ para Windows
- Yarn: `npm install -g yarn`
- NestJS CLI: `npm install -g @nestjs/cli`
---

## Levantar el proyecto en local

### 1. Clonar el repositorio

```bash
git clone https://github.com/tu-usuario/colabs.git
cd colabs
```

### 2. Crear el archivo de variables de entorno

```bash
cp .env.example .env
```

Edita el `.env` y completa los valores necesarios (ver sección Variables de entorno). Para las notificaciones push hace falta además el JSON de la cuenta de servicio de Firebase (ver "Credenciales de Firebase" en esa misma sección).

### 3. Levantar los contenedores

```bash
docker compose up -d
```

Esto levanta PostgreSQL + PostGIS, Redis, NestJS y Nginx automáticamente.

### 4. Verificar que todo está corriendo

```bash
docker compose ps
```

Deberías ver todos los servicios con estado `running`.

### 5. Verificar la API

```
http://localhost:8080/api        → API principal
http://localhost:8080/docs       → Swagger (documentación)
http://localhost:5051            → pgAdmin (administrador de BD)
```

### Comandos útiles

```bash
# Ver logs de todos los servicios
docker compose logs -f

# Ver logs solo del backend
docker compose logs -f backend

# Reiniciar solo el backend
docker compose restart backend

# Compilar y correr los tests (siempre dentro del contenedor)
docker compose exec backend yarn build
docker compose exec backend yarn test

# Detener todo
docker compose down

# ⚠️ Detener y eliminar volúmenes: BORRA TODOS LOS DATOS de la BD
docker compose down -v
```

---

## Estructura del repositorio

```
colabs/
├── colabs-backend/          → API NestJS
│   ├── src/
│   │   ├── modules/         → módulos del negocio
│   │   │   ├── auth/
│   │   │   ├── users/
│   │   │   ├── admin/
│   │   │   ├── gateway/
│   │   │   ├── comment-request/
│   │   │   ├── profile-colab/
│   │   │   ├── occupation/
│   │   │   ├── service-request/
│   │   │   ├── proposal/
│   │   │   ├── conversation/
│   │   │   ├── message/
│   │   │   ├── post/
│   │   │   ├── favorite/
│   │   │   ├── notification/    → notificaciones, tokens de dispositivo y push (FCM)
│   │   │   ├── report/
│   │   │   ├── suggestion/
│   │   │   ├── support/
│   │   │   ├── statistics/
│   │   │   └── storage/         → URLs prefirmadas para Backblaze B2
│   │   ├── common/          → código reutilizable
│   │   │   ├── decorators/
│   │   │   ├── entities/
│   │   │   ├── enums/
│   │   │   ├── filters/
│   │   │   ├── guards/
│   │   │   ├── interceptors/
│   │   │   ├── interfaces/
│   │   │   ├── pipes/
│   │   │   ├── services/
│   │   │   └── utils/
│   │   ├── config/          → configuración centralizada
│   │   │   ├── database.config.ts
│   │   │   ├── redis.config.ts
│   │   │   ├── storage.config.ts
│   │   │   ├── firebase.config.ts
│   │   │   └── jwt.config.ts
│   │   ├── database/
│   │   │   ├── migrations/  → cambios de esquema versionados
│   │   │   ├── data-source.ts
│   │   │   └── seeds/       → datos iniciales
│   │   ├── app.module.ts
│   │   └── main.ts
│   ├── Dockerfile
│   └── package.json
├── colabs_frontend/         → App Flutter (Flutter + BloC)
├── nginx/
│   └── nginx.conf
├── secrets/                 → credenciales (JSON de Firebase). NO va en git
├── docker-compose.yml
├── .env.example             → plantilla de variables (sí va en git)
├── .env                     → variables reales (NO va en git)
├── .gitignore
└── README.md
```

### Estructura interna de cada módulo

```
modules/auth/
├── dto/                     → forma de los datos que entran (request)
│   ├── login.dto.ts
│   └── register.dto.ts
├── entities/                → definición de tablas (TypeORM)
│   └── user-provider.entity.ts
├── auth.module.ts           → declara e importa todo lo del módulo
├── auth.controller.ts       → define los endpoints (rutas HTTP)
└── auth.service.ts          → lógica de negocio
```

---

### Estructura del frontend (Flutter)

```
colabs_frontend/
├── lib/
│ ├── main.dart → entrada de la app, inyección de dependencias
│ ├── app.dart → MaterialApp, tema y rutas
│ ├── core/ → código transversal
│ │ ├── constants/ → colores, textos, tamaños
│ │ ├── network/ → cliente Dio + AuthInterceptor
│ │ ├── routes/ → 8 rutas nombradas en app_router.dart
│ │ ├── storage/ → pendiente: wrapper de secure storage
│ │ └── theme/ → tema global Material
│ ├── features/ → módulos del negocio
│ │ ├── splash/ → verificación JWT con /auth/me
│ │ ├── auth/ → login, register, Google Sign In
│ │ ├── home/ → shell, bottom nav, feed, carrusel ocupaciones
│ │ ├── profile/ → drawer, perfil, become colab, edit colab
│ │ ├── search/ → búsqueda de colaboradores con paginación
│ │ ├── favorites/ → favoritos del demandante (bloc, data) + posts likeados (PostFavoritesBloc)
│ │ ├── statistics/ → estadísticas de servicios, tasa, promedio y meta mensual
│ │ ├── feed/ → pendiente
│ │ ├── chat/ → pendiente
│ │ └── service_request/ → pendiente
│ └── shared/
│ └── widgets/ → widgets reutilizables globales
├── assets/
│ ├── images/ → slides del carrusel welcome
│ └── icons/ → logos de Google y Apple
├── test/
└── pubspec.yaml
```

### Estructura interna de cada feature (Flutter)

```
features/auth/
├── bloc/                        → AuthBloc, AuthEvent, AuthState
├── data/                        → llamadas HTTP y repositorio
├── models/                      → JSON → objeto Dart
└── pages/                       → pantallas y widgets del módulo
```
---

## Autenticación

- Email + contraseña (provider: `local`)
- Google OAuth 2.0 (mobile — implementado)
- Facebook OAuth 2.0 (pendiente)
- Apple Sign In (pendiente — Apple lo exige en iOS al ofrecer login con Google, o una alternativa equivalente)
Todos los providers se almacenan en la tabla `user_providers`. Un usuario puede tener múltiples providers vinculados a la misma cuenta.

Flujo Google OAuth — Mobile (implementado)

```
Flutter → google_sign_in SDK → obtiene idToken de Google
Flutter → POST /api/auth/google/mobile con idToken
NestJS  → valida idToken con Google OAuth2Client
        → busca o crea usuario en PostgreSQL
        → emite JWT propio de Colabs
Flutter ← recibe JWT → lo guarda en FlutterSecureStorage
        → usa JWT en todas las requests
```

Flujo local — Email/Contraseña (implementado)

```
Flutter → POST /api/auth/login con email y password
NestJS  → valida credenciales → emite JWT
Flutter ← recibe JWT → lo guarda en FlutterSecureStorage
```

El JWT dura 7 días, es stateless y no hay refresh token. El WebSocket se autentica con ese mismo JWT (`auth: { token }`) y se desconecta cuando el token vence.

---

## Modelo de datos

### Módulo — Usuarios y autenticación

**`users`**
| Campo | Tipo |
|---|---|
| id | uuid PK |
| email | string |
| name | string |
| last_name | string |
| phone_number | string |
| image_profile | string |
| date_birth | date |
| gender | string |
| registration_date | timestamp |
| status | string |

**`user_providers`**
| Campo | Tipo |
|---|---|
| id | uuid PK |
| user_id | uuid FK → users |
| provider | string (`local` \| `google` \| `facebook` \| `apple`) |
| provider_id | string (nullable) |
| password_hash | string (nullable) |

**`admin_users`**
| Campo | Tipo |
|---|---|
| id | uuid PK |
| name | string |
| email | string |
| password_hash | string |
| role_admin | string (`super_admin` \| `moderator`) |
| created_at | timestamp |
| status | string |

---

### Módulo — Colaborador y servicios

**`profile_colab`**
| Campo | Tipo |
|---|---|
| id | uuid PK |
| user_id | uuid FK → users |
| description | string |
| experience | string |
| dni | string |
| verification_status | string |
| dni_image | string (nullable) |
| certifications | string (nullable) |
| profile_video | string (nullable — reservado V2) |
| status | string |

**`occupation`** — catálogo de oficios definido por Colabs
| Campo | Tipo |
|---|---|
| id | uuid PK |
| name | string |
| image | string |
| status | string |

**`profile_colab_occupations`** — tabla intermedia M a M
| Campo | Tipo |
|---|---|
| profile_colab_id | uuid FK → profile_colab |
| occupation_id | uuid FK → occupation |

**`service_request`**
| Campo | Tipo |
|---|---|
| id | uuid PK |
| user_id | uuid FK → users |
| occupation_id | uuid FK → occupation |
| location | geography(POINT, 4326) — PostGIS. Ubicación exacta: solo la ven el dueño y el ganador |
| approx_location | geography(POINT, 4326) — nullable. La misma ubicación desplazada 150–400 m al crear la solicitud; es la que ven los demás colaboradores. `select: false` en la entidad |
| direction | string (dirección legible en texto). Solo la ven el dueño y el ganador |
| description | string |
| profile_colab_id | uuid FK → profile_colab (nullable — solo en solicitudes directas, Flujo C) |
| reopened_from_id | uuid (nullable, único — solicitud cancelada de la que se reabrió) |
| creation_date | timestamp |
| acceptance_date | timestamp |
| completion_date | timestamp |
| cancelled_by | string (nullable — enum `CancelledBy`, quién canceló) |
| cancelled_at | timestamptz (nullable) |
| status | string (`pending` \| `accepted` \| `in_progress` \| `completed` \| `cancelled` \| `disputed`) |

**`proposal`**
| Campo | Tipo |
|---|---|
| id | uuid PK |
| profile_colab_id | uuid FK → profile_colab |
| service_request_id | uuid FK → service_request |
| amount | decimal |
| status | string |

**`comment_request`** — 1 a 1 con service_request
| Campo | Tipo |
|---|---|
| id | uuid PK |
| user_id | uuid FK → users |
| service_request_id | uuid FK → service_request |
| comment | string |
| rating | int |
| creation_date | timestamp |
| status | string |

**`profile_colab_favorites`** — favoritos del demandante
| Campo | Tipo |
|---|---|
| id | uuid PK |
| user_id | uuid FK → users (demandante) |
| profile_colab_id | uuid FK → profile_colab |
| status | string |
| created_at | timestamp |

Índice único `(user_id, profile_colab_id)` — evita duplicados.

---

### Módulo — Chat

**`conversation`**
| Campo | Tipo |
|---|---|
| id | uuid PK |
| user_id | uuid FK → users |
| profile_colab_id | uuid FK → profile_colab |
| post_id | uuid FK → post (nullable) |
| service_request_id | uuid FK → service_request (nullable) |
| status | string (`pending` \| `open` \| `offer_sent` \| `accepted` \| `closed` \| `expired`) |
| expires_at | timestamp (nullable — 24h desde que colaborador queda libre) |
| created_at | timestamp |

**`message`**
| Campo | Tipo |
|---|---|
| id | uuid PK |
| conversation_id | uuid FK → conversation |
| sender_id | uuid FK → users |
| content | string |
| type | string (`text` \| `offer` \| `system`) |
| amount | decimal (nullable — solo si type = `offer`) |
| is_read | boolean |
| created_at | timestamp |

---

### Módulo — Feed social

**`post`**
| Campo | Tipo |
|---|---|
| id | uuid PK |
| profile_colab_id | uuid FK → profile_colab |
| description | string |
| media | jsonb (array de URLs públicas de Backblaze B2) |
| price | decimal (nullable — precio referencial) |
| creation_date | timestamp |
| status | string |

**`post_like`** — PK compuesta
| Campo | Tipo |
|---|---|
| user_id | uuid FK → users |
| post_id | uuid FK → post |
| created_at | timestamp |

**`post_comment`**
| Campo | Tipo |
|---|---|
| id | uuid PK |
| user_id | uuid FK → users |
| post_id | uuid FK → post |
| comment | string |
| creation_date | timestamp |

**`user_follows`** — PK compuesta, auto-relación
| Campo | Tipo |
|---|---|
| follower_id | uuid FK → users |
| following_id | uuid FK → users |
| created_at | timestamp |

### API — Endpoints del módulo de posts

Todos requieren JWT (Bearer token).

| Método | Ruta | Descripción |
|---|---|---|
| POST | `/api/posts` | Crear post (solo colaborador) |
| GET | `/api/posts` | Feed paginado (`page`, `limit`, `profileColabId?`) |
| GET | `/api/posts/favorites` | Posts likeados por el usuario — orden por like más reciente, solo posts activos, paginado `{data, total, page, lastPage}` |
| GET | `/api/posts/:id` | Detalle de un post |
| DELETE | `/api/posts/:id` | Eliminar mi post (soft delete) |
| POST | `/api/posts/:id/like` | Dar like (403 si ya existe) |
| DELETE | `/api/posts/:id/like` | Quitar like (404 si no existe) |
| POST | `/api/posts/:id/comments` | Comentar un post |
| GET | `/api/posts/:id/comments` | Ver comentarios |

> El cliente móvil trata el 403 (like duplicado) y el 404 (unlike sin like) como éxito idempotente — tolera la desincronización de estado entre tabs sin bloquear la UI.

---

### Módulo — Notificaciones y soporte

**`notification`**
| Campo | Tipo |
|---|---|
| id | uuid PK |
| user_id | uuid FK → users |
| admin_sender_id | uuid FK → admin_users (nullable) |
| type | string |
| title | string |
| body | string |
| entity_type | string (`service_request` \| `proposal` \| `post` \| `profile_colab` \| null) |
| entity_id | uuid (nullable — polimórfico, no FK formal) |
| data | jsonb (nullable — datos extra según el tipo, p. ej. `distanceKm` en `proposal_received`) |
| is_read | boolean |
| creation_date | timestamp |

**`device_tokens`** — tokens push, uno por dispositivo
| Campo | Tipo |
|---|---|
| id | uuid PK |
| user_id | uuid FK → users (`ON DELETE CASCADE`) |
| token | string (único en toda la tabla) |
| platform | string (`android` \| `ios`) |
| updated_at | timestamptz |

**`report`**
| Campo | Tipo |
|---|---|
| id | uuid PK |
| reporter_id | uuid FK → users |
| reported_user_id | uuid FK → users |
| service_request_id | uuid FK → service_request (nullable) |
| admin_user_id | uuid FK → admin_users (nullable) |
| category | string |
| date | timestamp |
| status | string |

**`suggestion`**
| Campo | Tipo |
|---|---|
| id | uuid PK |
| user_id | uuid FK → users |
| admin_user_id | uuid FK → admin_users (nullable) |
| description | string |
| date | timestamp |
| status | string |

**`support`**
| Campo | Tipo |
|---|---|
| id | uuid PK |
| user_id | uuid FK → users |
| admin_user_id | uuid FK → admin_users (nullable) |
| description | string |
| date | timestamp |
| status | string |

### API — Endpoints de notificaciones

Todos requieren JWT (Bearer token).

| Método | Ruta | Descripción |
|---|---|---|
| GET | `/api/notifications` | Mis notificaciones |
| GET | `/api/notifications/enriched` | Con datos del solicitante y de la solicitud. `serviceRequest.direction` solo viene para el dueño o el colaborador ganador; para el resto es `null` |
| PATCH | `/api/notifications/:id/read` | Marcar una como leída |
| PATCH | `/api/notifications/read-all` | Marcar todas como leídas |
| DELETE | `/api/notifications/:id` | Eliminar una notificación |
| POST | `/api/device-tokens` | Registrar el token push de este dispositivo `{ token, platform }` (upsert) |
| DELETE | `/api/device-tokens` | Quitar el token de este dispositivo `{ token }` (al cerrar sesión) |

### Notificaciones push (FCM)

Toda notificación creada con `notificationService.notify()` se guarda en `notification` y, en segundo plano, se envía como push a los dispositivos del usuario.

```
Flutter → firebase_messaging → obtiene el token del dispositivo
Flutter → POST /api/device-tokens { token, platform }
          (tras iniciar sesión, al abrir la app con sesión y en onTokenRefresh)
NestJS  → guarda el token (único por dispositivo; máximo 10 por usuario)
...
NestJS  → notify() → FCM → dispositivo
Flutter → DELETE /api/device-tokens { token }
          (al cerrar sesión, ANTES de borrar el JWT)
```

- **El token es del dispositivo, no de la persona:** si ya existía, pasa al usuario que inicia sesión. Por eso hay que quitarlo al cerrar sesión.
- **Payload mínimo:** título, cuerpo y `data` con `notificationId`, `type`, `entityType` y `entityId`. Nunca la dirección; el detalle se pide por HTTP autenticado.
- **No bloquea:** el envío corre en segundo plano; un fallo de FCM se registra y no rompe quien creó la notificación.
- **Tokens muertos:** si FCM dice que el token no está registrado o es inválido, se borra. Los errores de credencial no borran nada (si apuntaran a otro proyecto, se vaciaría la tabla).
- **Sin credenciales:** si falta `FIREBASE_CREDENTIALS_PATH` o es inválido, el backend arranca igual con el push desactivado y lo avisa en el log.
- La app de Flutter debe pertenecer al **mismo proyecto de Firebase** que la cuenta de servicio del backend (mismo `project_id`); si no, FCM responde `mismatched-credential`.
- El WebSocket (`emitNewServiceRequest`, `emitNewNotification`) se mantiene para la app en primer plano.

---

## Almacenamiento de imágenes (Backblaze B2)

El backend **nunca recibe el archivo**: solo entrega una URL prefirmada y Flutter sube directo a B2.

```
Flutter → comprime la imagen (~1080px, calidad 80)
Flutter → POST /api/storage/presign { kind, contentType, size }   (JWT)
NestJS  ← valida tipo y tamaño → devuelve { uploadUrl, key, publicUrl }
Flutter → PUT uploadUrl (binario, mismo Content-Type)
Flutter → guarda publicUrl (o key) en el recurso: POST /api/posts, perfil, etc.
```

| `kind` | Bucket | Qué se guarda en BD |
|---|---|---|
| `post` | público | `publicUrl` en `post.media` |
| `avatar` | público | `publicUrl` en `users.image_profile` |
| `dni` | **privado** | solo la `key` en `profile_colab.dni_image` |

- Formatos permitidos: `image/jpeg`, `image/png`, `image/webp`. Máximo 5 MB.
- La URL prefirmada expira en 5 minutos y firma Content-Type y Content-Length.
- Ruta del objeto: `{kind}/{userId}/{uuid}.{ext}`.
- Los archivos privados se leen con `presignRead(key)` (aún no expuesto; será para el panel admin).

**Probar con curl:**
```bash
curl -X POST http://localhost:8080/api/storage/presign \
  -H "Authorization: Bearer <JWT>" -H "Content-Type: application/json" \
  -d '{"kind":"post","contentType":"image/jpeg","size":77389}'

curl -X PUT "<uploadUrl>" -H "Content-Type: image/jpeg" --data-binary @foto.jpg

El PUT no imprime nada: HTTP 200 con cuerpo vacío es lo normal.
```

---

## Redis — ubicación de colaboradores

La ubicación del colaborador nunca toca PostgreSQL. Se guarda en Redis con la clave `colab:<userId>` y un TTL de 2 horas (`LOCATION_TTL_SECONDS`, por defecto 7200).

```json
{
  "lat": -12.046,
  "lng": -77.042,
  "occupationIds": ["uuid-occupation-1"]
}
```

- `PUT /api/profile-colab/me/location` — activa la disponibilidad o renueva el TTL (la app lo envía periódicamente mientras está abierta).
- `DELETE` en la misma ruta — desactiva la disponibilidad.
- **Disponible = la clave existe.** No hay estado "ocupado": todo colaborador disponible y cercano recibe todas las solicitudes de su ocupación (los servicios duran días y ninguna solicitud debe perderse).
- Esta ubicación solo sirve para filtrar y ordenar por cercanía; el colaborador nunca ve la ubicación de otros colaboradores.

---

## Variables de entorno

Copia `.env.example` a `.env` y completa los valores:

```env
# Base de datos
DATABASE_USER=
DATABASE_PASSWORD=
DATABASE_DB=colabs

# Backend
BACKEND_PORT=3000
NODE_ENV=development

# pgAdmin
PGADMIN_EMAIL=
PGADMIN_PASSWORD=

# JWT
JWT_SECRET=
JWT_EXPIRES_IN=7d

# Redis
REDIS_HOST=redis
REDIS_PORT=6379
LOCATION_TTL_SECONDS=7200

# OAuth — Google
GOOGLE_CLIENT_ID=
GOOGLE_CLIENT_SECRET=
GOOGLE_CALLBACK_URL=

# Backblaze B2 (S3-compatible)
B2_KEY_ID=
B2_APPLICATION_KEY=
B2_ENDPOINT=https://s3.us-east-005.backblazeb2.com
B2_REGION=us-east-005
B2_PUBLIC_BUCKET=
B2_PRIVATE_BUCKET=
B2_PUBLIC_BASE_URL=

# Firebase (push) — ruta DENTRO del contenedor del JSON de la cuenta de servicio
FIREBASE_CREDENTIALS_PATH=/secrets/firebase-service-account.json

Toda variable nueva también debe listarse en environment del servicio backend en docker-compose.yml.
```

### Credenciales de Firebase (push)

1. En Firebase Console → *Project settings → Service accounts → Generate new private key* (proyecto `colabs-496100`; hay que ser Owner o tener el permiso).
2. Guarda el `.json` en la carpeta `secrets/` junto a `docker-compose.yml`. Está en `.gitignore` y **nunca** se commitea ni se pega en chats o PRs.
3. En `.env`, `FIREBASE_CREDENTIALS_PATH` debe ser la ruta **dentro del contenedor**, con barra inicial: `/secrets/<nombre-del-archivo>.json`. El `docker-compose.yml` monta `./secrets` en `/secrets` como solo lectura.
4. `docker compose up -d` (un `restart` no relee el `.env`) y verifica sin imprimir la llave:
   ```bash
   docker compose exec backend sh -c 'node -e "const c=require(process.env.FIREBASE_CREDENTIALS_PATH); console.log(c.project_id, c.client_email)"'
   ```
5. Si una llave se filtra (commit, chat), se revoca en Firebase Console y se genera otra.

---

## Fechas y zona horaria

- Los instantes se guardan como `timestamptz` (UTC); `date_birth` es `date`.
- El backend corre con `TZ=UTC` y la API devuelve fechas ISO con `Z`.
- Flutter convierte a hora local con `toLocal()`.

## Notas de entorno (Yarn / Docker)

- El contenedor del backend usa **Node 24 LTS** (`node:24-alpine`). Node 20 ya no tiene soporte y las versiones actuales de `firebase-admin` exigen Node 22 o superior.
- El proyecto usa **Yarn 1.22.22** (`packageManager` fijado en `package.json`). No usar Yarn Berry: crea `.pnp.*`, `.yarn/` y reescribe `yarn.lock`.
- Instala dependencias **dentro del contenedor** y, al cambiar `package.json`, reconstruye:
  ```bash
  docker compose down
  docker compose up -d --build
  ```
- En Windows: `git config core.autocrlf input` (el repo fuerza LF con `.gitattributes`).
---

## Seeds — datos iniciales

Ejecutar una vez después de levantar los contenedores:

```bash
docker exec -it colabs_backend yarn seed
```

Inserta las 20 ocupaciones iniciales del catálogo. Es idempotente — seguro correrlo múltiples veces.

**Ocupaciones incluidas:**
Electricidad, Gasfitería, Carpintería, Albañilería, Pintura, Jardinería, Cerrajería, Fumigación, Limpieza del hogar, Mudanza, Refrigeración y AC, Techado, Soldadura, Mecánica, Electrónica, Repostería, Costura y Confección, Fotografía, Clases particulares.

---

## Dependencias del backend (NestJS)

```bash
# Core
@nestjs/common @nestjs/core @nestjs/platform-express

# Base de datos
@nestjs/typeorm typeorm pg @nestjs/config

# Autenticación
@nestjs/passport @nestjs/jwt passport passport-local
passport-jwt passport-google-oauth20 passport-facebook bcrypt

# Validación
class-validator class-transformer

# Redis
ioredis @nestjs/cache-manager cache-manager-ioredis

# WebSockets
@nestjs/websockets @nestjs/platform-socket.io socket.io

# Documentación
@nestjs/swagger swagger-ui-express

# Almacenamiento (Backblaze B2 vía S3)
@aws-sdk/client-s3 @aws-sdk/s3-request-presigner

# Google (login mobile)
google-auth-library

# Notificaciones push (FCM)
firebase-admin

# Utilidades
uuid
```

---

## Dependencias del frontend (Flutter)

```yaml
# Instaladas actualmente
flutter_bloc: ^8.1.6
equatable: ^2.0.5
dio: ^5.7.0
flutter_secure_storage: ^9.2.2
smooth_page_indicator: ^1.2.0+3
google_sign_in: ^6.2.2

# image_picker, flutter_image_compress → selección y compresión de imágenes antes de subir a B2
# google_maps_flutter, geolocator, geocoding → mapa y ubicación
# socket_io_client → chat en tiempo real
# image_picker → subida de imágenes
# firebase_messaging → notificaciones push (pendiente)
# flutter_facebook_auth, sign_in_with_apple → auth social pendiente
# shared_preferences, intl, uuid → utilidades generales
```

---

## Decisiones de arquitectura

- **Sin Clean Architecture por ahora** — módulos nativos de NestJS. Se evalúa migrar cuando el proyecto lo justifique.
- **Firebase solo para push (FCM).** La autenticación (Google OAuth + JWT propio), el storage y la base de datos son independientes de Firebase.
- **Backblaze B2** para almacenamiento (Cloudinary se descartó por costo). Subida directa desde Flutter con URLs prefirmadas; la compresión se hace en el cliente. Bucket público para posts/avatars y privado para DNI. Antes de producción: Cloudflare CDN al frente y llaves B2 separadas por bucket.
- **PostgreSQL en contenedor Docker** para desarrollo. Se evalúa managed database en producción.
- **Tracking visual de ruta** — se implementa en versión posterior. Primera versión solo muestra estados.
- **Panel de administración** — se construye después de la app móvil.
- **Ganador único del servicio.** El ganador es el colaborador con una propuesta aceptada (Flujos A y C) o con la conversación de post aceptada (Flujo B). Es la única regla que usan iniciar, completar, cancelar, el detalle y el historial.
- **Dirección aproximada.** Al crear una solicitud se guarda `location` (exacta) y `approx_location` (desplazada 150–400 m con `crypto.randomInt`). Todo lo que ve un colaborador antes de ser elegido (radio de 5 km, `distanceKm`, pin, evento de WebSocket, tarjetas de notificaciones) usa la aproximada y nunca incluye `direction`: medir contra la exacta permitiría triangularla moviendo la propia ubicación. Flutter dibuja una zona (círculo), no un pin exacto. La dirección y la ubicación exactas solo las ven el dueño y el ganador.
- **Autorización de solicitudes.** `GET /service-requests/:id` responde 404 (no 403) a quien no participa; un colaborador solo la ve si es el ganador, el destinatario de una directa, tiene una propuesta, o es una solicitud abierta, pendiente, de su ocupación y a ≤ 5 km. `PATCH /:id/status` solo acepta `cancelled`; aceptar, iniciar, completar y cancelar tienen su propio endpoint. Una solicitud directa (Flujo C) solo la ve y cotiza el colaborador elegido.
- **Estadísticas de servicios** — un “servicio ofrecido” es un `service_request` con estado `completed`, `completion_date` no nulo y colaborador ganador (`profile_colab_id` o propuesta aceptada). Esta definición aplica solo a barras, total y tasa. Los cortes de fecha se calculan en UTC. El Flujo B queda excluido de esas tres métricas por ahora; hay un `TODO` en `statistics.service.ts`.
- **Reseñas y promedio** — una reseña pertenece al colaborador que hizo el servicio: `comment_request` activa, `service_request` completado, ganador por `sr.profile_colab_id` o propuesta aceptada; en el Flujo B, si no hay propuesta aceptada, por la conversación vinculada con `post_id`. El promedio de Estadísticas usa la misma fuente que el perfil público y no exige `completion_date`.
---

## Estado del proyecto

### Backend (NestJS)
- [x] Definición del producto y casos de uso
- [x] Modelo de datos v2.0
- [x] Decisiones de stack y arquitectura
- [x] Repositorio GitHub configurado
- [x] Docker Compose + Dockerfile + Nginx
- [x] Estructura de carpetas NestJS
- [x] Módulo de autenticación (local + Google OAuth mobile)
- [x] Módulo de usuarios
- [x] Módulo de perfil colaborador (CRUD + búsqueda con query)
- [x] Módulo de ocupaciones
- [x] Módulo de posts y feed
- [x] Módulo de conversaciones y mensajes
- [x] Módulo de service request y propuestas
- [x] Módulo de estadísticas (servicios, tasa, promedio y meta mensual)
- [x] Módulo de almacenamiento (Backblaze B2, URLs prefirmadas)
- [x] Módulo de notificaciones (en la app + push con FCM)
- [ ] Eliminación de cuenta (requisito de Google Play y App Store)
- [ ] Módulo de interacción, rachas y puntuación
- [ ] Módulo de suscripción
- [ ] Google Maps — la migración es de Flutter; el backend no llama a APIs de mapas
- [ ] Panel de administración

### Frontend (Flutter)
- [x] Entorno Flutter configurado (Windows + emulador Android)
- [x] Estructura de carpetas por features
- [x] Core — colores, tema, rutas, cliente HTTP
- [x] Splash screen con verificación JWT real (/auth/me)
- [x] Welcome screen con carrusel auto-scroll (3 slides)
- [x] Login con email/contraseña conectado al backend
- [x] Register completo conectado al backend
- [x] Google Sign In mobile
- [x] AuthBloc completo con manejo de errores
- [x] Home shell con bottom nav (5 tabs)
- [x] Feed de posts con paginación e infinite scroll
- [x] Carrusel de ocupaciones en home
- [x] Drawer con info del usuario
- [x] Página de perfil (básico y colaborador)
- [x] Flujo "Convertirse en colaborador" con selector de ocupaciones
- [x] Edición de perfil de colaborador
- [x] Búsqueda de colaboradores con paginación y filtro query
- [x] Pantalla "Mis solicitudes" con estados y link a chat
- [x] Finalizar servicio con slider (colaborador ganador)
- [x] Servicios completados visibles (HEAD 3 demandante + HEAD 4 colaborador)
- [x] Chat cerrado en solo-lectura tras completar
- [x] Calificación del servicio por el demandante (estrellas + comentario opcional)
- [x] Chat en tiempo real (WebSocket + Socket.io)
- [x] Flujo B completo — consulta desde post, oferta y aceptación
- [x] Flujo A — pantalla de mapa con solicitud por ubicación
- [x] Flujo C — re-solicitar desde historial con mapa y geocoding
- [x] Pantallas de soporte (help center, reporte, sugerencia, contacto)
- [x] Detalle de solicitud con mapa de fondo
- [x] Lista de conversaciones con interlocutor correcto
- [x] Burbujas de mensaje estilo WhatsApp
- [x] Botón central — solicitud tipo InDriver
- [ ] Historial de servicios
- [x] Favoritos
- [x] Posts favoritos — like en feed y sección "Publicaciones" en tab Favoritos
- [x] Vista de estadísticas (barras, total, tasa, promedio y meta mensual)
- [ ] Notificaciones
- [x] Vista pública de colaborador
- [ ] Subida de imágenes (BackBlaze B2)
- [ ] Modulo de categorias de servicios
- [ ] Nueva paleta de colores fijos
- [ ] Panel de administración

---

## 🔧 Deuda técnica conocida

| Issue | Impacto | Prioridad |
|---|---|---|
| WebSocket persistente en chat | Performance — reconecta por cada conversación | Media |
| currentUserId via ProfileBloc en router | Frágil si perfil no cargado | Baja |
| withOpacity deprecado (~45 usos) | Warning de lint | Baja |
| Cruce de datos en Flutter para ícono de mensaje | Performance — backend debería devolver conversationId en my-requests | Media |
| Google Maps — migrar desde OpenStreetMap (mapa y Nominatim) | Mejor cobertura en Perú; los resultados de Geocoding/Directions de Google no pueden mostrarse sobre un mapa que no sea de Google | Alta |
| Validar en POST /posts que las URLs de media pertenezcan al usuario | Seguridad — hoy se acepta cualquier URL | Alta |
| Validar el avatar y el DNI subidos (tipo y propietario) | Seguridad | Alta |
| Regla de lifecycle para uploads huérfanos en B2 | Costo de almacenamiento | Media |
| Separar llaves B2 por bucket antes de producción | Seguridad | Alta |
| Limpieza periódica de `device_tokens` sin renovar (> ~60 días) | Una sesión vencida o app desinstalada puede seguir recibiendo pushes | Media |
| `findNearbyCollaborators` usa `KEYS` en Redis | Performance — pasar a `SCAN` o a un índice geoespacial | Media |
| Historial y notificaciones sin paginación | Performance al crecer la lista | Media |
| Notificaciones: `markAsRead` y `remove` responden 200 vacío si no existe; sin contador de no leídas | Consistencia de la API | Baja |
| Producción: cerrar `/docs` y los puertos publicados, contraseña de Redis, `yarn install --frozen-lockfile`, fijar la imagen de Node, secretos fuera del repo | Seguridad / despliegue | Alta |

> Nota: la pantalla "Mis servicios" del colaborador (a cargo de otro equipo) quedó cubierta por la vista HEAD 4 con completadas visibles; por eso el Flujo A se marca Completo.

---

## Migraciones

Las migraciones se ejecutan **dentro del contenedor del backend**, porque las variables `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD` y `DB_NAME` solo existen en el entorno de Docker:

```bash
docker compose exec backend yarn migration:run
docker compose exec backend yarn migration:revert
```

Para generar una migración nueva:

```bash
docker compose exec backend yarn migration:generate src/database/migrations/NombreDeLaMigracion
```

Fuera de producción `migrationsRun` está activo y las migra al arrancar. En producción se ejecutan explícitamente y `synchronize` debe estar en `false`: el esquema solo cambia vía migraciones.

El `DataSource` que usan los comandos está en `src/database/data-source.ts`.

### Pendiente antes del despliegue

- **Migración baseline de producción:** cuando `synchronize` sea `false`, hay que generar y aplicar una migración baseline con el esquema actual (incluyendo PostGIS) antes de las migraciones incrementales, empezando por `uq_reports_service_request_id`.
- **Cambios de esquema hechos con `synchronize` en desarrollo** que necesitan su migración:
  - `service_requests.cancelled_by` y `service_requests.cancelled_at`.
  - `service_requests.approx_location`, con este backfill único para las solicitudes existentes:
    ```sql
    UPDATE service_requests
    SET approx_location = ST_Project(location, 150 + random() * 250, radians(random() * 360))
    WHERE approx_location IS NULL AND location IS NOT NULL;
    ```
  - Tabla `device_tokens` (con índice único sobre `token`).
  - `post_comments.parent_comment_id`: uuid nullable, FK autorreferencial a `post_comments(id)` con `ON DELETE SET NULL` e índice `idx_post_comments_parent_comment_id`.

---

## Flujo de trabajo Git

Usamos **GitHub Flow** adaptado con rama `develop` como integración.

### Ramas

| Rama | Propósito |
|---|---|
| `main` | Código en producción. Nadie pushea directo aquí. |
| `develop` | Integración. Aquí se unen todos los cambios probados. |
| `feature/xxx` | Una rama por funcionalidad. Sale de develop, vuelve a develop. |
| `fix/xxx` | Corrección de bugs. Sale de develop. |
| `hotfix/xxx` | Bugs críticos en producción. Sale de main. |

### Convención de nombres de ramas
feature/auth-login
feature/user-registration
fix/jwt-expiration
hotfix/critical-login-error
docs/update-readme
chore/install-dependencies

### Conventional Commits

Todo commit debe seguir este formato:
tipo(alcance): descripción corta en minúsculas

| Tipo | Cuándo usarlo |
|---|---|
| `feat` | Nueva funcionalidad |
| `fix` | Corrección de bug |
| `chore` | Dependencias, configuración |
| `docs` | Documentación |
| `refactor` | Reorganizar sin cambiar funcionalidad |
| `test` | Agregar o corregir tests |
| `style` | Formato, espacios, punto y coma |

Ejemplos correctos:
feat(auth): add google oauth login
fix(auth): resolve jwt token expiration issue
chore(deps): install typeorm and pg
docs(readme): add git workflow section

### Flujo día a día

**1. Antes de empezar cualquier tarea — siempre desde develop actualizado:**
```bash
git checkout develop
git pull origin develop
git checkout -b feature/nombre-de-la-tarea
```

**2. Mientras trabajas — commits pequeños y frecuentes:**
```bash
git add .
git commit -m "feat(auth): add jwt token generation"
```

**3. Cuando terminas — compila, prueba, sube tu rama y abre un Pull Request:**
```bash
docker compose exec backend yarn build
docker compose exec backend yarn test
git push origin feature/nombre-de-la-tarea
```

**4. Después del merge — limpia tu rama local:**
```bash
git checkout develop
git pull origin develop
git branch -d feature/nombre-de-la-tarea
```
---

### Sincronizar tu rama cuando otros mergean PRs

Si estás trabajando en tu rama y un compañero mergeó un PR a `develop`:

**1. Guarda tus cambios actuales:**
```bash
git add .
git commit -m "feat(x): work in progress"
```

**2. Baja los cambios remotos sin aplicarlos:**
```bash
git fetch origin
```

**3. Reescribe tu rama encima del develop actualizado:**
```bash
git rebase origin/develop
```

**4. Si hay conflictos — resuélvelos y continúa:**
```bash
# Abre el archivo en conflicto, resuelve manualmente y luego:
git add archivo-con-conflicto.ts
git rebase --continue
```

**5. Sube tu rama actualizada:**
```bash
git push origin feat/tu-rama --force-with-lease
```

> ⚠️ El `--force-with-lease` es necesario después de un rebase porque reescribiste el historial, y es más seguro que `--force`: no pisa commits que alguien más haya subido a tu rama.
> Solo úsalo en tus ramas personales — nunca en `develop` ni `main`.

**¿Cuándo hacer esto?**
- Cada vez que se mergee un PR a `develop`
- Al inicio del día antes de empezar a trabajar
- Antes de abrir un PR

---

### ¿Qué es un Pull Request (PR)?

Un PR es una solicitud para integrar tu rama a `develop`. Es el momento donde el equipo revisa el código antes de que entre al proyecto.

**Un PR debe tener:**
- Título con formato Conventional Commits: `feat(auth): google oauth login`
- Descripción completa: qué hace, **decisiones técnicas** y **cómo probarlo localmente**. Si cambia un contrato de la API, también el impacto en Flutter
- Build y tests en verde
- Al menos **1 aprobación** del equipo antes de mergear

**Cómo mergearlo:**
Usar siempre **Squash and merge** — agrupa todos tus commits en uno solo y mantiene el historial limpio.

**Nunca mergees tu propio PR** — siempre que otro integrante lo revise primero.

### Reglas de ramas en GitHub

Ir a **Settings → Branches → Add branch ruleset** y configurar para `main` y `develop`:

- ✅ Require a pull request before merging
- ✅ Required approvals: 1
- ✅ Require branches to be up to date before merging
- ✅ Block force pushes

Esto evita pushes directos accidentales a las ramas protegidas.

### Resumen visual
develop
│
├── feature/auth-login ──────────────── PR → develop
├── feature/user-profile ────────────── PR → develop
└── feature/occupation-crud ─────────── PR → develop
│
PR → main (release)
