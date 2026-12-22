# Banking Architecture Lab — Con Cells, ASO y APX

## 1. Visión general

**OpenBanking** es un proyecto personal de Home Banking Full Stack que simula una arquitectura bancaria distribuida. Su objetivo es construir un canal digital con **Open Cells**, una capa de exposición e integración de servicios inspirada en **ASO**, y una capa de negocio inspirada en **APX**.

El proyecto permitirá a un cliente:

- Consultar su perfil y sus cuentas.
- Consultar saldos y movimientos.
- Realizar transferencias entre cuentas.
- Consultar el histórico de transferencias.

> **Alcance arquitectónico:** ASO y APX son plataformas y arquitecturas empresariales concretas. Este proyecto reproduce responsabilidades y patrones similares, pero no utiliza ni replica la infraestructura propietaria de BBVA.

## 2. Arquitectura técnica

La solución se compone de tres aplicaciones independientes:

1. **HomeBanking Cells:** canal digital y presentación.
2. **HomeBanking ASO:** exposición, adaptación y orquestación de APIs.
3. **HomeBanking APX:** lógica de negocio y persistencia bancaria.

```mermaid
flowchart TD
    C["HomeBanking Cells<br/>Open Cells · Lit · TypeScript"]
    A["HomeBanking ASO<br/>Spring Boot · Java 21<br/>REST · DTOs · Security · Orchestration"]
    P["HomeBanking APX<br/>Spring Boot · Java 21<br/>Business Rules · Domain Services"]
    DB[("MySQL<br/>Customer · Account · Transaction · Transfer")]

    C <-->|"HTTPS · REST · JSON"| A
    A <-->|"Internal REST · JSON"| P
    P <--> DB
```

### 2.1. Responsabilidades

| Capa | Tecnología | Responsabilidad |
|---|---|---|
| Canal | Open Cells, Lit, TypeScript | Interfaz, navegación, estado y experiencia de usuario |
| Servicios | Spring Boot, Java 21 | APIs para el canal, validación, adaptación y orquestación |
| Negocio | Spring Boot, Java 21 | Reglas bancarias, operaciones y consistencia |
| Persistencia | MySQL, Spring Data JPA | Almacenamiento de datos bancarios |

**Regla de comunicación:** Cells nunca accede directamente a APX. Toda petición del canal pasa por ASO. APX no conoce Cells ni depende de sus modelos.

### 2.2. Flujo de consulta de cuentas

1. Cells solicita `GET /aso/api/v1/accounts`.
2. ASO valida el token e identifica al cliente autenticado.
3. ASO invoca `GET /apx/internal/v1/customers/{customerId}/accounts`.
4. APX recupera las cuentas y sus saldos.
5. APX devuelve sus modelos de respuesta.
6. ASO adapta la respuesta al DTO público del canal.
7. Cells actualiza la interfaz.

Los DTOs públicos de ASO se mantienen separados de las entidades y modelos internos de APX.

## 3. Estructura de repositorios

Se utilizará un monorepo para facilitar el desarrollo y despliegue conjunto.

```text
openbanking/
├── frontend/
│   └── homebanking-cells/
├── backend/
│   ├── homebanking-aso/
│   └── homebanking-apx/
├── infrastructure/
│   ├── docker/
│   └── mysql/
├── docs/
│   ├── architecture/
│   ├── api/
│   └── decisions/
├── docker-compose.yml
└── README.md
```

### 3.1. ASO: estructura de paquetes

```text
com.anton.homebanking.aso
├── account/
│   ├── controller/
│   ├── service/
│   ├── client/
│   ├── dto/
│   └── mapper/
├── transaction/
│   ├── controller/
│   ├── service/
│   ├── client/
│   └── dto/
├── transfer/
│   ├── controller/
│   ├── service/
│   ├── client/
│   └── dto/
├── customer/
│   ├── controller/
│   ├── service/
│   ├── client/
│   └── dto/
├── security/
├── exception/
└── configuration/
```

| Componente | Responsabilidad |
|---|---|
| Controller | Recibir peticiones HTTP |
| Service | Orquestar operaciones |
| Client | Consumir endpoints APX |
| DTO | Contratos de entrada y salida |
| Mapper | Transformar modelos |
| Security | Autenticación y autorización |
| Exception | Normalización de errores |

### 3.2. APX: estructura de paquetes

```text
com.anton.homebanking.apx
├── account/
│   ├── controller/
│   ├── service/
│   ├── domain/
│   ├── repository/
│   └── dto/
├── transaction/
│   ├── controller/
│   ├── service/
│   ├── domain/
│   ├── repository/
│   └── dto/
├── transfer/
│   ├── controller/
│   ├── service/
│   ├── domain/
│   ├── repository/
│   └── dto/
├── customer/
│   ├── controller/
│   ├── service/
│   ├── domain/
│   ├── repository/
│   └── dto/
├── shared/
│   ├── exception/
│   ├── audit/
│   └── configuration/
└── security/
```

APX será propietario de las entidades y reglas de negocio. Será una aplicación modular única, no un microservicio por dominio.

## 4. Módulos funcionales

| Módulo | Responsabilidad ASO | Responsabilidad APX |
|---|---|---|
| Customer | Consultar perfil | Gestionar clientes |
| Account | Consultar cuentas | Gestionar cuentas y saldos |
| Transaction | Consultar movimientos | Registrar movimientos |
| Transfer | Solicitar y consultar transferencias | Ejecutar transferencias |

Relaciones principales:

- Un cliente puede tener varias cuentas.
- Una cuenta puede tener muchos movimientos.
- Una transferencia tiene una cuenta de origen y otra de destino.
- Una transferencia completada genera dos movimientos contables: débito y crédito.

### 4.1. Customer

**Objetivo:** identificar al cliente y recuperar sus datos bancarios.

Campos iniciales:

```java
public class Customer {
    private Long id;
    private String documentNumber;
    private String firstName;
    private String lastName;
    private String email;
    private CustomerStatus status;
}
```

```java
public enum CustomerStatus {
    ACTIVE,
    BLOCKED,
    INACTIVE
}
```

### 4.2. Account

**Objetivo:** gestionar las cuentas bancarias.

```java
public class Account {
    private Long id;
    private String iban;
    private AccountType type;
    private BigDecimal balance;
    private String currency;
    private AccountStatus status;
    private Customer customer;
}
```

```java
public enum AccountType {
    CURRENT,
    SAVINGS
}

public enum AccountStatus {
    ACTIVE,
    BLOCKED,
    CLOSED
}
```

Decisiones:

- El saldo será `BigDecimal`, nunca `double`.
- El IBAN será único.
- Una cuenta bloqueada no podrá realizar transferencias.
- La consulta y operación sobre cuentas estará limitada al cliente autenticado.

### 4.3. Transaction

**Objetivo:** registrar y consultar movimientos bancarios.

```java
public class Transaction {
    private Long id;
    private Account account;
    private TransactionType type;
    private BigDecimal amount;
    private BigDecimal balanceAfter;
    private String description;
    private LocalDateTime createdAt;
    private Transfer transfer;
}
```

```java
public enum TransactionType {
    CREDIT,
    DEBIT
}
```

Cada movimiento tendrá su propio identificador y quedará asociado a la cuenta afectada. `balanceAfter` permitirá conocer el saldo de la cuenta inmediatamente después de registrar el movimiento.

### 4.4. Transfer

**Objetivo:** ejecutar transferencias entre cuentas.

```java
public class Transfer {
    private Long id;
    private String reference;
    private Account sourceAccount;
    private Account destinationAccount;
    private BigDecimal amount;
    private String concept;
    private TransferStatus status;
    private LocalDateTime createdAt;
}
```

```java
public enum TransferStatus {
    COMPLETED,
    REJECTED
}
```

Para el MVP, la transferencia será síncrona: o se completa íntegramente o se rechaza. No habrá estados intermedios de procesamiento.

## 5. Contratos API de ASO

API pública consumida por Cells:

- Base URL local: `http://localhost:8080/aso`
- Prefijo de versión: `/api/v1`
- Formato: JSON
- Transporte: HTTPS en entornos desplegados

### 5.1. Customer API

| Método | Endpoint | Descripción |
|---|---|---|
| GET | `/api/v1/customers/me` | Consultar perfil del cliente autenticado |

Respuesta de ejemplo:

```json
{
  "id": "CUS-001",
  "firstName": "Anton",
  "lastName": "Blagodarnyy",
  "email": "anton@example.com"
}
```

El cliente se identifica a partir del usuario autenticado. El frontend no enviará libremente el identificador de cliente para consultar su perfil.

### 5.2. Account API

| Método | Endpoint | Descripción |
|---|---|---|
| GET | `/api/v1/accounts` | Listar cuentas del cliente |
| GET | `/api/v1/accounts/{accountId}` | Consultar una cuenta |

Ejemplo:

```http
GET /aso/api/v1/accounts
```

Respuesta:

```json
{
  "accounts": [
    {
      "id": "ACC-001",
      "iban": "ES1200000000000000000001",
      "type": "CURRENT",
      "balance": 2450.75,
      "currency": "EUR",
      "status": "ACTIVE"
    },
    {
      "id": "ACC-002",
      "iban": "ES1200000000000000000002",
      "type": "SAVINGS",
      "balance": 5000.00,
      "currency": "EUR",
      "status": "ACTIVE"
    }
  ]
}
```

### 5.3. Transaction API

| Método | Endpoint | Descripción |
|---|---|---|
| GET | `/api/v1/accounts/{accountId}/transactions` | Consultar movimientos |
| GET | `/api/v1/accounts/{accountId}/transactions/{transactionId}` | Consultar un movimiento |

Parámetros de consulta:

```http
GET /aso/api/v1/accounts/ACC-001/transactions?from=2026-12-01&to=2026-12-20&page=0&size=20
```

Respuesta:

```json
{
  "content": [
    {
      "id": "TRX-001",
      "type": "DEBIT",
      "amount": 45.50,
      "description": "Compra supermercado",
      "balanceAfter": 2450.75,
      "createdAt": "2026-12-18T12:30:00"
    }
  ],
  "page": 0,
  "size": 20,
  "totalElements": 1,
  "totalPages": 1
}
```

Se utilizará paginación para evitar devolver todo el histórico de movimientos.

### 5.4. Transfer API

| Método | Endpoint | Descripción |
|---|---|---|
| POST | `/api/v1/transfers` | Realizar transferencia |
| GET | `/api/v1/transfers/{transferId}` | Consultar transferencia |
| GET | `/api/v1/transfers` | Consultar histórico de transferencias |

Petición:

```http
POST /aso/api/v1/transfers
Authorization: Bearer <token>
Idempotency-Key: 7f4b2c10-1234-4567
Content-Type: application/json
```

```json
{
  "sourceAccountId": "ACC-001",
  "destinationIban": "ES1200000000000000000002",
  "amount": 150.00,
  "concept": "Transferencia ahorro"
}
```

Respuesta:

```json
{
  "id": "TRF-001",
  "reference": "20261220-000001",
  "status": "COMPLETED",
  "sourceAccountId": "ACC-001",
  "destinationIban": "ES1200000000000000000002",
  "amount": 150.00,
  "currency": "EUR",
  "createdAt": "2026-12-20T12:30:00"
}
```

La cabecera `Idempotency-Key` será obligatoria. Si el usuario reintenta una petición por un fallo de red o pulsa dos veces el botón, la misma operación no se ejecutará dos veces. La clave y el resultado se persistirán en APX, asociados al ámbito de cliente y operación. Reutilizar una clave con un payload diferente devolverá un conflicto.

## 6. Contratos internos de APX

APX tendrá una API independiente, no accesible desde el navegador.

- Base URL local: `http://localhost:8081/apx`
- Prefijo: `/internal/v1`
- Consumidor: ASO autenticado como servicio.

### 6.1. Customer

| Método | Endpoint | Función |
|---|---|---|
| GET | `/internal/v1/customers/{customerId}` | Obtener cliente |

### 6.2. Account

| Método | Endpoint | Función |
|---|---|---|
| GET | `/internal/v1/customers/{customerId}/accounts` | Obtener cuentas del cliente |
| GET | `/internal/v1/customers/{customerId}/accounts/{accountId}` | Obtener cuenta |

### 6.3. Transaction

| Método | Endpoint | Función |
|---|---|---|
| GET | `/internal/v1/accounts/{accountId}/transactions` | Consultar movimientos |
| GET | `/internal/v1/accounts/{accountId}/transactions/{transactionId}` | Consultar movimiento |

### 6.4. Transfer

| Método | Endpoint | Función |
|---|---|---|
| POST | `/internal/v1/transfers` | Ejecutar transferencia |
| GET | `/internal/v1/transfers/{transferId}` | Consultar transferencia |

Ejemplo de petición de ASO a APX:

```json
{
  "customerId": "CUS-001",
  "sourceAccountId": "ACC-001",
  "destinationIban": "ES1200000000000000000002",
  "amount": 150.00,
  "concept": "Transferencia ahorro"
}
```

El `customerId` será obtenido y validado por ASO a partir de la identidad autenticada. APX no debe confiar ciegamente en un identificador proporcionado por el canal.

ASO y APX utilizarán autenticación de servicio a servicio, mediante OAuth2 Client Credentials o un mecanismo equivalente para el entorno local. El token del usuario no será el mecanismo de autenticación interna entre ambos servicios.

## 7. Reglas de negocio y consistencia

### 7.1. Validaciones de transferencia

Antes de ejecutar una transferencia:

1. El cliente debe existir y estar activo.
2. La cuenta de origen debe pertenecer al cliente autenticado.
3. La cuenta de origen debe estar activa.
4. La cuenta de destino debe existir y estar activa.
5. La cuenta de origen y la de destino no pueden ser la misma.
6. El importe debe ser positivo y respetar la escala monetaria.
7. Debe existir saldo suficiente.
8. Ambas cuentas deben utilizar la misma moneda.
9. Deben respetarse los límites de transferencia.

### 7.2. Flujo de transferencia

```mermaid
sequenceDiagram
    participant C as Cells
    participant A as ASO
    participant P as APX
    participant DB as MySQL

    C->>A: POST /api/v1/transfers
    A->>A: Validar token y petición
    A->>P: POST /internal/v1/transfers
    P->>DB: Iniciar transacción
    P->>DB: Comprobar idempotencia
    P->>DB: Bloquear cuentas
    P->>P: Validar reglas de negocio
    P->>DB: Debitar cuenta de origen
    P->>DB: Acreditar cuenta de destino
    P->>DB: Registrar transferencia
    P->>DB: Registrar dos movimientos
    P->>DB: Guardar resultado idempotente
    P->>DB: Commit
    P-->>A: Transferencia completada
    A-->>C: HTTP 201 Created
```

### 7.3. Atomicidad y concurrencia

La transferencia se ejecutará dentro de una transacción de APX con `@Transactional`.

```java
@Transactional
public Transfer executeTransfer(TransferRequest request) {
    // Comprobar idempotencia.
    // Cargar y bloquear las cuentas.
    // Validar cliente, cuentas, importe y saldo.
    // Debitar cuenta de origen.
    // Acreditar cuenta de destino.
    // Registrar transferencia.
    // Registrar movimiento DEBIT.
    // Registrar movimiento CREDIT.
    // Persistir resultado idempotente.
    // Devolver transferencia.
}
```

Si falla una operación, se revierte la transacción completa. Los errores de negocio deben propagarse como excepciones que provoquen rollback cuando corresponda.

Medidas adicionales:

- Bloqueo de las dos cuentas en orden determinista, por ejemplo, por ID, para reducir deadlocks.
- Control de idempotencia persistente.
- Restricciones de integridad en MySQL.
- Auditoría de operaciones.
- Importes y moneda validados en servidor.

## 8. Seguridad

### 8.1. Autenticación y autorización

Se utilizará OAuth2/OIDC con Keycloak en desarrollo y Spring Security en ASO.

Flujo:

1. El usuario inicia sesión.
2. El proveedor de identidad emite un JWT.
3. Cells envía el token a ASO.
4. ASO valida firma, emisor, audiencia y expiración.
5. ASO identifica al cliente y comprueba sus permisos.
6. ASO se autentica ante APX como servicio autorizado.
7. APX valida la identidad del servicio y aplica las comprobaciones de negocio y titularidad.

APX no debe asumir que una petición es legítima únicamente porque procede de la red interna. Se protegerá también el acceso interno.

### 8.2. Reglas de seguridad

- No almacenar contraseñas en texto plano.
- No confiar en identificadores de cliente enviados por el frontend.
- Comprobar titularidad en operaciones de cuentas.
- No exponer APX al navegador ni a Internet.
- Mantener secretos fuera del repositorio.
- Utilizar HTTPS en entornos desplegados.
- No registrar tokens ni datos sensibles en logs.

## 9. Gestión de errores

ASO expondrá un formato uniforme de error:

```json
{
  "timestamp": "2026-12-20T16:00:00",
  "status": 422,
  "code": "INSUFFICIENT_FUNDS",
  "message": "Insufficient account balance",
  "path": "/api/v1/transfers",
  "correlationId": "req-123456"
}
```

Códigos principales:

| HTTP | Código | Significado |
|---|---|---|
| 400 | VALIDATION_ERROR | Petición incorrecta |
| 401 | UNAUTHORIZED | Sin autenticación |
| 403 | FORBIDDEN | Sin permisos |
| 404 | ACCOUNT_NOT_FOUND | Cuenta inexistente |
| 409 | IDEMPOTENCY_CONFLICT | Clave reutilizada con otra petición |
| 422 | INSUFFICIENT_FUNDS | Saldo insuficiente |
| 422 | ACCOUNT_BLOCKED | Cuenta bloqueada |
| 500 | INTERNAL_ERROR | Error interno |

Se utilizará `@RestControllerAdvice` para centralizar el tratamiento de excepciones. ASO traducirá errores internos de APX a contratos públicos estables, sin filtrar detalles de implementación.

## 10. Arquitectura del frontend Cells

El frontend utilizará Open Cells, Lit y TypeScript. La estructura funcional propuesta es:

```text
homebanking-cells/
└── src/
    ├── app/
    │   ├── app.ts
    │   ├── routing/
    │   └── configuration/
    ├── pages/
    │   ├── dashboard/
    │   ├── accounts/
    │   ├── transactions/
    │   └── transfers/
    ├── components/
    │   ├── account-card/
    │   ├── balance-card/
    │   ├── transaction-list/
    │   ├── transfer-form/
    │   └── navigation/
    ├── services/
    │   ├── customer.service.ts
    │   ├── account.service.ts
    │   ├── transaction.service.ts
    │   └── transfer.service.ts
    ├── models/
    │   ├── account.model.ts
    │   ├── transaction.model.ts
    │   └── transfer.model.ts
    └── shared/
        ├── http/
        ├── auth/
        └── utils/
```

### 10.1. Pantallas del MVP

| Pantalla | Funcionalidad |
|---|---|
| Dashboard | Resumen de cuentas, saldo y actividad reciente |
| Accounts | Listado y detalle de cuentas |
| Transactions | Histórico de movimientos y filtros |
| Transfers | Formulario, confirmación y justificante |

El estado compartido se gestionará mediante las capacidades de Cells/Open Cells. Se evitará que cada componente realice peticiones redundantes para obtener información que ya está disponible en el estado de la aplicación.

## 11. Tecnologías

| Componente | Tecnología |
|---|---|
| Frontend | Open Cells, Lit, TypeScript |
| Backend ASO | Java 21, Spring Boot |
| Backend APX | Java 21, Spring Boot |
| Seguridad | Spring Security, OAuth2/OIDC, JWT, Keycloak |
| Persistencia | MySQL, Spring Data JPA |
| Testing | JUnit 5, Mockito, Testcontainers |
| Contratos | REST, JSON, OpenAPI |
| Infraestructura | Docker, Docker Compose |
| CI/CD | GitHub Actions |
| Monitorización | Prometheus y Grafana |

## 12. Infraestructura local

Puertos propuestos:

| Aplicación | Puerto |
|---|---:|
| Cells | 4200 |
| ASO | 8080 |
| APX | 8081 |
| MySQL | 3306 |
| Keycloak | 8180 |

Se utilizará una instancia de MySQL con dos bases de datos lógicas:

- `homebanking_aso`: configuración o datos propios de ASO, si fueran necesarios.
- `homebanking_apx`: datos bancarios y persistencia del negocio.

Inicialmente ASO no necesita almacenar cuentas ni movimientos. APX será el propietario de esos datos.

## 13. Plan de implementación

El desarrollo se realizará de abajo arriba, empezando por el core bancario.

### Fase 1 — APX: core bancario

- Crear el proyecto Spring Boot.
- Configurar MySQL y JPA.
- Implementar Customer y Account.
- Implementar Transaction.
- Implementar Transfer.
- Desarrollar las reglas de negocio.
- Implementar transferencias transaccionales.
- Añadir tests de reglas, concurrencia e idempotencia.

**Criterio de salida:** APX puede ejecutar transferencias y los tests demuestran que los saldos y movimientos mantienen la integridad ante errores y reintentos.

### Fase 2 — ASO: API Services

- Crear el proyecto Spring Boot.
- Definir contratos REST públicos.
- Implementar DTOs y mappers.
- Crear clientes HTTP para APX.
- Implementar validación y gestión de errores.
- Integrar autenticación y autorización.
- Documentar APIs con OpenAPI.

### Fase 3 — Cells: canal digital

- Configurar Open Cells.
- Implementar routing.
- Crear componentes reutilizables.
- Implementar servicios HTTP.
- Construir dashboard, cuentas, movimientos y transferencias.
- Integrar autenticación.

### Fase 4 — Integración

- Integrar login y sesión.
- Ejecutar transferencias desde Cells.
- Gestionar errores y reintentos.
- Añadir pruebas end-to-end.
- Verificar los permisos y la titularidad de las cuentas.

### Fase 5 — Calidad e infraestructura

- Completar pruebas unitarias y de integración.
- Configurar Docker Compose.
- Añadir CI/CD.
- Incorporar logs estructurados y correlation IDs.
- Añadir métricas y monitorización.

## 14. Decisiones arquitectónicas

| Decisión | Elección |
|---|---|
| Arquitectura | ASO y APX independientes |
| Comunicación | REST síncrono |
| Identificadores | UUID en contratos públicos; IDs internos según modelo |
| Dinero | BigDecimal |
| Persistencia | MySQL + JPA |
| Transacciones | ACID en APX |
| Seguridad de usuario | OAuth2/OIDC + JWT |
| Seguridad interna | Autenticación servicio a servicio |
| Contratos | DTOs independientes |
| Testing | JUnit, Mockito y Testcontainers |
| Despliegue | Docker |

## 15. Primer entregable: APX

El primer incremento debe dejar funcionando:

1. Creación de clientes.
2. Creación de cuentas.
3. Consulta de cuentas.
4. Consulta de saldos.
5. Transferencias entre cuentas.
6. Registro de movimientos.

No se comenzará la integración con ASO hasta que APX pueda ejecutar correctamente una transferencia y demostrar mediante tests que mantiene la integridad de los saldos.

---

## 16. Alcance y limitaciones del MVP

Este proyecto es una simulación educativa. No se conectará a sistemas bancarios reales ni gestionará dinero real.

Para mantener un alcance controlado:

- No se implementan pagos externos ni transferencias SEPA reales.
- No se integran redes de tarjetas ni proveedores de pagos.
- No se implementan préstamos ni tarjetas en el MVP.
- No se utiliza mensajería asíncrona inicialmente.
- No se pretende reproducir componentes internos o infraestructura propietaria de BBVA.

Las cuentas y clientes serán datos de prueba. Los identificadores y datos personales de los ejemplos son ficticios.
