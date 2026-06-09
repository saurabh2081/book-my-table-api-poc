# Book My Table API — Solution Design & Technical Documentation

> **Version:** v1.0.0 | **Runtime:** Mule 4.11.2 | **Owner:** com.mycompany  
> **Published:** 2026-06-09 | **Environment Support:** local, dev, qa, prod

---

## Table of Contents

1. [Overview](#1-overview)
2. [Solution Design](#2-solution-design)
   - [Business Context](#21-business-context)
   - [Key Design Decisions](#22-key-design-decisions)
   - [API Operations](#23-api-operations)
   - [Security Design](#24-security-design)
3. [Technical Solution Design](#3-technical-solution-design)
   - [Project Structure](#31-project-structure)
   - [Technology Stack](#32-technology-stack)
   - [Component Breakdown](#33-component-breakdown)
   - [Data Models](#34-data-models)
   - [Error Handling](#35-error-handling)
   - [Environment Configuration](#36-environment-configuration)
4. [Flow Diagram](#4-flow-diagram)
5. [Reference Architecture Diagram](#5-reference-architecture-diagram)
6. [API Reference](#6-api-reference)

---

## 1. Overview

The **Book My Table API** is a MuleSoft-powered Experience API that provides a unified interface for managing restaurant table bookings. It exposes RESTful endpoints for full **CRUD** operations — Create, Retrieve, Update, and Delete — against a backend relational database. The API is secured with HTTP Basic Authentication enforced via Anypoint API Manager policy.

---

## 2. Solution Design

### 2.1 Business Context

| Aspect | Detail |
|---|---|
| **System** | Restaurant Booking Management |
| **API Type** | Experience API (System API pattern) |
| **Consumers** | Web / Mobile front-end clients |
| **Backend** | Relational Database (CRUD via DB Connector) |
| **Security** | Basic Auth (Anypoint API Manager Policy) |
| **Protocol** | HTTPS / REST + JSON |

### 2.2 Key Design Decisions

| Decision | Choice | Rationale |
|---|---|---|
| API-first design | RAML 1.0 | Contract-first ensures consumer alignment before implementation |
| Routing | APIkit Router | Auto-generates flows from RAML contract; enforces schema validation |
| Error handling | Global Error Handler | Centralised, consistent error response format across all flows |
| Security | Basic Auth Policy (Anypoint) | Lightweight auth enforced at the gateway layer, no code changes needed |
| Configuration | Environment-specific YAML properties | Separates config from code; supports multi-env promotion |
| Logging | Structured logging with correlation ID | Enables end-to-end traceability via `transactionId` |

### 2.3 API Operations

| HTTP Method | Endpoint | Operation | Description |
|---|---|---|---|
| `GET` | `/api/v1/getBookings` | **Retrieve All Bookings** | Returns a list of all active restaurant bookings from the database |
| `POST` | `/api/v1/createBooking` | **Create Booking** | Creates a new table booking record in the database |
| `PUT` | `/api/v1/updateBooking/{bookingId}` | **Update Booking** | Updates an existing booking (date, time, guests, status) |
| `DELETE` | `/api/v1/deleteBooking/{bookingId}` | **Delete Booking** | Removes a booking record from the database by ID |

### 2.4 Security Design

Authentication is enforced at the **Anypoint API Manager** gateway layer using a **Basic Authentication Policy**. No credentials are processed inside the Mule application itself.

```
Client Request
    │
    ▼
[Anypoint API Gateway]
    │── Basic Auth Policy (API Manager)
    │       ├── Valid credentials  → forwards request to Mule app
    │       └── Invalid / missing  → 401 Unauthorized (blocked at gateway)
    ▼
[Mule Application — book-my-table-api-poc]
```

---

## 3. Technical Solution Design

### 3.1 Project Structure

```
book-my-table-api-poc/
├── src/main/
│   ├── mule/
│   │   ├── main.xml               ← HTTP Listener + APIkit Router (entry point)
│   │   ├── global.xml             ← Global configs: HTTP, properties, error handler ref
│   │   ├── error.xml              ← Global error handler (BAD_REQUEST, NOT_FOUND, etc.)
│   │   ├── common/
│   │   │   └── common.xml         ← Shared sub-flow (reusable cross-cutting logic)
│   │   └── implementation/
│   │       └── implementation.xml ← Business logic sub-flow (DB calls per operation)
│   └── resources/
│       ├── api/
│       │   ├── book-my-table-api.raml   ← RAML 1.0 API contract
│       │   ├── datatypes/               ← RAML data type definitions
│       │   └── examples/                ← JSON request/response examples
│       ├── dwl/
│       │   ├── MetadataJSON.dwl         ← Sets correlation ID + metadata variables
│       │   └── p-ceOrderResponse.dwl    ← Standard response wrapper transform
│       └── properties/
│           ├── config-local.yaml
│           ├── config-dev.yaml
│           ├── config-qa.yaml
│           ├── config-prod.yaml
│           └── common/config-common.yaml
```

### 3.2 Technology Stack

| Component | Technology | Version |
|---|---|---|
| Runtime | Mule Runtime | 4.11.2 |
| API Framework | MuleSoft APIkit | Auto-configured |
| Transport | Mule HTTP Connector | Current |
| Data Transform | DataWeave 2.0 | Built-in |
| Build Tool | Mule Maven Plugin | 4.7.0 |
| API Contract | RAML | 1.0 |
| Security Policy | Basic Auth (API Manager) | Gateway-enforced |
| Backend | Relational Database | Via DB Connector |
| Logging | Log4j2 + Structured logging | Built-in |

### 3.3 Component Breakdown

#### `main.xml` — Entry Point Flow

```
[HTTP Listener :8081]
    │  path: ${common.http.listener.path}
    ▼
[EE Transform — setTransactionProperties]
    │  Executes MetadataJSON.dwl → sets vars.metadata.correlationId
    ▼
[APIkit Router]
    │  Routes request to the matched operation flow
    ▼
[Operation-specific flow] → [implementation-sub-flow] → [Response Transform]
```

| Step | Component | Purpose |
|---|---|---|
| 1 | HTTP Listener | Accepts all inbound HTTP requests on port 8081 |
| 2 | EE Transform (MetadataJSON.dwl) | Generates `correlationId` for distributed tracing |
| 3 | APIkit Router | Routes to correct operation flow based on HTTP method + path |

#### `implementation.xml` — Business Logic Sub-flow

The `implementation-sub-flow` is the central business logic layer. For each API operation, this sub-flow is responsible for:

1. **Transform** — Map inbound payload to the DB operation format (DataWeave)
2. **DB Operation** — Execute `SELECT`, `INSERT`, `UPDATE`, or `DELETE` via the Database Connector
3. **common-sub-flow** — Cross-cutting concerns (audit logging, pre/post hooks)

| Operation | DB Action | DataWeave Transform |
|---|---|---|
| GET /getBookings | `SELECT * FROM bookings` | Map ResultSet → `Booking[]` |
| POST /createBooking | `INSERT INTO bookings (...)` | Map request → INSERT params |
| PUT /updateBooking/{id} | `UPDATE bookings SET ... WHERE bookingId = :id` | Map request → UPDATE params |
| DELETE /deleteBooking/{id} | `DELETE FROM bookings WHERE bookingId = :id` | Extract `bookingId` from URI params |

#### `error.xml` — Global Error Handler

Handles all Mule/APIkit errors centrally and returns a standardised `ErrorResponse` JSON:

```json
{
  "transactionId": "<correlationId>",
  "status": "failed",
  "errors": [{
    "errorCode": 400,
    "errorType": "APIKIT:BAD_REQUEST",
    "errorMessage": "Invalid request payload"
  }]
}
```

| Error Type | HTTP Status | Scenario |
|---|---|---|
| `APIKIT:BAD_REQUEST` | 400 | Schema validation failure |
| `APIKIT:NOT_FOUND` | 404 | Resource not found |
| `APIKIT:METHOD_NOT_ALLOWED` | 405 | Wrong HTTP method |
| `APIKIT:NOT_ACCEPTABLE` | 406 | Unsupported Accept header |
| `APIKIT:UNSUPPORTED_MEDIA_TYPE` | 415 | Unsupported Content-Type |
| `ANY` | 500 | Unhandled/system exception |

#### Standard Response Wrapper

All successful responses are wrapped in a uniform envelope via `p-ceOrderResponse.dwl`:

```json
{
  "transactionId": "<correlationId>",
  "status": "Success",
  "response": { ...actual payload... }
}
```

### 3.4 Data Models

#### Booking (Full Record)

| Field | Type | Required | Description |
|---|---|---|---|
| `bookingId` | `string` | Yes | Unique booking identifier (e.g. `BK-1001`) |
| `restaurantName` | `string` | Yes | Name of the restaurant |
| `customerName` | `string` | Yes | Full name of the customer |
| `email` | `string` | Yes | Customer email address |
| `phone` | `string` | Yes | Customer phone number |
| `bookingDate` | `date-only` | Yes | Date of booking (`YYYY-MM-DD`) |
| `bookingTime` | `string` | Yes | Time of booking (`HH:mm`, 24-hr) |
| `numberOfGuests` | `integer` | Yes | Number of guests (min: 1) |
| `tableNumber` | `integer` | Yes | Assigned table number (min: 1) |
| `status` | `enum` | Yes | `CONFIRMED` \| `PENDING` \| `CANCELLED` |

#### CreateBookingRequest

Same as `Booking` minus `bookingId` and `status` (auto-generated/defaulted by the backend). `tableNumber` is optional.

#### CreateBookingResponse

| Field | Type | Description |
|---|---|---|
| `bookingId` | `string` | Generated booking ID |
| `status` | `enum` | Initial booking status |
| `message` | `string` | Human-readable confirmation message |
| `timestamp` | `datetime` | ISO-8601 creation timestamp |

### 3.5 Error Handling

```
Request arrives
    │
    ├── APIkit validation fails  → global-error-handler → 4xx ErrorResponse
    │
    ├── DB operation fails       → global-error-handler → 500 ErrorResponse  
    │
    └── Unhandled exception      → global-error-handler → 500 ErrorResponse
```

All error responses include `transactionId` for correlation with application logs.

### 3.6 Environment Configuration

The environment is selected at startup via the `mule.env` global property (default: `dev`).

| Property File | Environment | Key Properties |
|---|---|---|
| `config-local.yaml` | local | DB host/port, HTTP listener path |
| `config-dev.yaml` | dev | Dev database connection, API base URI |
| `config-qa.yaml` | qa | QA database connection |
| `config-prod.yaml` | prod | Production database, TLS settings |
| `config-common.yaml` | all | Shared properties (timeouts, log level) |

---

## 4. Flow Diagram

The following diagram illustrates the request processing flow for all CRUD operations.

```mermaid
flowchart TD
    Client(["🖥️ Client\n(Web / Mobile)"])

    subgraph Gateway["Anypoint API Gateway"]
        BAPolicy["🔐 Basic Auth Policy\n(API Manager)"]
    end

    subgraph MuleApp["Mule Application — book-my-table-api-poc"]
        direction TB
        Listener["HTTP Listener\n:8081"]
        MetaTransform["EE Transform\nsetTransactionProperties\n(MetadataJSON.dwl)"]
        APIkitRouter["APIkit Router\n(RAML Contract Enforced)"]

        subgraph OperationFlows["Operation Flows"]
            direction LR
            GetFlow["GET /getBookings"]
            PostFlow["POST /createBooking"]
            PutFlow["PUT /updateBooking/{id}"]
            DelFlow["DELETE /deleteBooking/{id}"]
        end

        ImplSubFlow["implementation-sub-flow\n(Business Logic)"]
        CommonSubFlow["common-sub-flow\n(Cross-cutting)"]

        subgraph DBLayer["Database Layer"]
            DBSelect["SELECT\n(Get All Bookings)"]
            DBInsert["INSERT\n(Create Booking)"]
            DBUpdate["UPDATE\n(Update Booking)"]
            DBDelete["DELETE\n(Delete Booking)"]
        end

        RespTransform["EE Transform\nsetResponse\n(p-ceOrderResponse.dwl)"]
        GlobalErrHandler["⚠️ Global Error Handler\n(error.xml)"]
    end

    DB[("📦 Database\n(Bookings Table)")]

    Client -->|"HTTP Request\n+ Basic Auth header"| BAPolicy
    BAPolicy -->|"401 — Invalid credentials"| Client
    BAPolicy -->|"Authenticated"| Listener
    Listener --> MetaTransform
    MetaTransform --> APIkitRouter
    APIkitRouter --> GetFlow
    APIkitRouter --> PostFlow
    APIkitRouter --> PutFlow
    APIkitRouter --> DelFlow
    GetFlow --> ImplSubFlow
    PostFlow --> ImplSubFlow
    PutFlow --> ImplSubFlow
    DelFlow --> ImplSubFlow
    ImplSubFlow --> CommonSubFlow
    ImplSubFlow --> DBSelect
    ImplSubFlow --> DBInsert
    ImplSubFlow --> DBUpdate
    ImplSubFlow --> DBDelete
    DBSelect --> DB
    DBInsert --> DB
    DBUpdate --> DB
    DBDelete --> DB
    DB --> RespTransform
    RespTransform -->|"200 — Wrapped JSON Response"| Client
    APIkitRouter -->|"Validation Error"| GlobalErrHandler
    ImplSubFlow -->|"Runtime Error"| GlobalErrHandler
    GlobalErrHandler -->|"4xx / 500 ErrorResponse"| Client
```

---

## 5. Reference Architecture Diagram

This diagram shows the component relationship and layered architecture of the system.

```mermaid
graph TB
    subgraph Consumers["API Consumers"]
        WebApp["🌐 Web Application"]
        MobileApp["📱 Mobile Application"]
    end

    subgraph AnypointPlatform["Anypoint Platform"]
        subgraph APIManager["API Manager"]
            BasicAuthPolicy["🔐 Basic Auth Policy"]
            RateLimitPolicy["⏱️ Rate Limiting Policy\n(optional)"]
        end

        subgraph ExchangeRegistry["Anypoint Exchange"]
            RAML["📄 RAML 1.0 Spec\nbook-my-table-api.raml"]
            DataTypes["📐 Data Types\n(Booking, CreateBookingRequest,\nCreateBookingResponse, ErrorResponse)"]
            Examples["📋 Examples\n(JSON Request/Response)"]
        end

        subgraph Runtime["CloudHub / Runtime Manager"]
            subgraph MuleApp2["Mule Application"]
                subgraph Mule_Entry["Entry Layer"]
                    HTTPListener2["HTTP Listener\n:8081"]
                    APIkitRouter2["APIkit Router"]
                end

                subgraph Mule_Process["Process Layer"]
                    DWTransform["DataWeave 2.0\nTransformations"]
                    ImplFlow["Implementation\nSub-flow"]
                    CommonFlow["Common\nSub-flow"]
                end

                subgraph Mule_Error["Error Layer"]
                    GlobalErr["Global Error Handler\n(error.xml)"]
                end

                subgraph Mule_Config["Configuration Layer"]
                    GlobalXML["global.xml\n(HTTP Config, Properties)"]
                    PropFiles["Environment Properties\nlocal / dev / qa / prod"]
                    Log4j2["log4j2.xml\n(Logging Config)"]
                end
            end
        end
    end

    subgraph Backend["Backend Systems"]
        DBConnector["🔌 Mule DB Connector"]
        RelationalDB[("🗄️ Relational Database\nbookings table")]
    end

    WebApp -->|"HTTPS + Basic Auth"| BasicAuthPolicy
    MobileApp -->|"HTTPS + Basic Auth"| BasicAuthPolicy
    BasicAuthPolicy --> HTTPListener2
    RAML -.->|"governs"| APIkitRouter2
    DataTypes -.->|"defines"| APIkitRouter2
    Examples -.->|"documents"| RAML
    HTTPListener2 --> APIkitRouter2
    APIkitRouter2 --> DWTransform
    DWTransform --> ImplFlow
    ImplFlow --> CommonFlow
    ImplFlow --> DBConnector
    ImplFlow -->|"on error"| GlobalErr
    GlobalXML -->|"configures"| HTTPListener2
    PropFiles -->|"injects"| GlobalXML
    Log4j2 -->|"configures"| MuleApp2
    DBConnector --> RelationalDB
```

---

## 6. API Reference

### Base URL

```
https://api.mycompany.com/book-my-table/v1
```

### Authentication

All requests require HTTP Basic Authentication:

```
Authorization: Basic <Base64(username:password)>
```

### Endpoints

#### GET /getBookings

Returns a list of all table bookings.

**Response 200**
```json
[
  {
    "bookingId": "BK-1001",
    "restaurantName": "The Gourmet Kitchen",
    "customerName": "John Doe",
    "email": "john.doe@example.com",
    "phone": "+1-202-555-0143",
    "bookingDate": "2026-06-15",
    "bookingTime": "19:30",
    "numberOfGuests": 4,
    "tableNumber": 12,
    "status": "CONFIRMED"
  }
]
```

---

#### POST /createBooking

Creates a new table booking.

**Request Body**
```json
{
  "restaurantName": "The Gourmet Kitchen",
  "customerName": "Alice Johnson",
  "email": "alice.johnson@example.com",
  "phone": "+1-202-555-0190",
  "bookingDate": "2026-06-20",
  "bookingTime": "18:45",
  "numberOfGuests": 3,
  "tableNumber": 8
}
```

**Response 200**
```json
{
  "bookingId": "BK-1003",
  "status": "CONFIRMED",
  "message": "Booking created successfully",
  "timestamp": "2026-06-09T10:15:30Z"
}
```

---

#### PUT /updateBooking/{bookingId}

Updates an existing booking by ID.

**URI Parameter:** `bookingId` — e.g. `BK-1001`

**Request Body** — Any subset of `CreateBookingRequest` fields to update.

**Response 200** — Updated `Booking` object.

---

#### DELETE /deleteBooking/{bookingId}

Deletes a booking by ID.

**URI Parameter:** `bookingId` — e.g. `BK-1001`

**Response 200**
```json
{
  "transactionId": "abc-123",
  "status": "Success",
  "response": {
    "message": "Booking BK-1001 deleted successfully"
  }
}
```

---

### Error Response Format

```json
{
  "transactionId": "<correlationId>",
  "status": "failed",
  "errors": [
    {
      "errorCode": 400,
      "errorType": "APIKIT:BAD_REQUEST",
      "errorMessage": "Invalid value for field 'bookingTime': must match HH:mm"
    }
  ]
}
```

| HTTP Status | Meaning |
|---|---|
| `400` | Bad Request — invalid/malformed request |
| `401` | Unauthorized — missing or invalid Basic Auth credentials |
| `404` | Not Found — bookingId does not exist |
| `405` | Method Not Allowed |
| `415` | Unsupported Media Type |
| `500` | Internal Server Error |

---

*This document is auto-published to Anypoint Exchange. For changes, update `exchange-docs/home.md` in the source repository.*
