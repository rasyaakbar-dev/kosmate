# KosMate Codebase Overview

KosMate is a Flutter application for boarding-house operations. It separates
users into `admin`, `owner`, and `tenant` roles and persists domain data in
Supabase PostgreSQL. Flutter services call Postgres directly for normal CRUD,
while Midtrans transactions are handled by an authenticated Supabase Edge
Function so the server key remains outside the client.

## System at a glance

```mermaid
flowchart LR
    User[Flutter app] --> Auth[Supabase Auth]
    User --> UI[Role-specific screens]
    UI --> SL[Service locator]
    SL --> Data[Domain services]
    Data --> DB[(PostgreSQL)]
    Data --> Storage[Supabase Storage]
    SL --> Midtrans[Midtrans Edge Function]
    Midtrans --> Provider[Midtrans Core API]
```

## Startup and authentication

1. `lib/main.dart` initializes Flutter bindings and Supabase.
2. `ServiceLocator.setup()` constructs all application services.
3. `KosMateApp` listens for password-recovery auth events and opens the reset
   password screen through the `kosmate://reset-password` deep link.
4. `SplashScreen` waits approximately 3.4 seconds, loads the current profile,
   and routes to the login screen or the role-specific main screen.
5. The role-specific screens use an `IndexedStack`, so tab state remains alive
   while the user navigates.

The public profile is stored in `public.users` and linked to Supabase Auth with
`auth_id`. A database trigger creates it from registration metadata. Database
RLS policies and trigger guards enforce role permissions in addition to the
client UI.

## Role capabilities

| Role | Main navigation | Core capabilities |
| --- | --- | --- |
| Admin | Home, Users, Houses, Profile | Platform statistics; user CRUD and role assignment; platform-wide house directory |
| Owner | Home, Rooms, Management, Profile | House and room CRUD; booking decisions; tenant lookup; payment and complaint management |
| Tenant | Home, Room, Payment, Profile | Browse rooms and houses; submit bookings; view tenancy details; submit complaints and receipts; manage Midtrans payments |

## Directory map

```text
lib/
  main.dart                       App startup, Supabase initialization, deep-link recovery
  core/
    constants/                    Table/bucket names and Supabase configuration
    di/                           Singleton service-locator setup
    errors/                       Application, auth, service, and validation exceptions
    theme/                        Material 3 theme and shared colors
    utils/                        Currency, date, and JSON conversion helpers
    widgets/                      Shared app bars, cards, sheets, controls, dialogs
  models/                         Immutable JSON/ID models and enum value types
  screens/
    admin/                        Administrator dashboard and CRUD screens
    auth/                         Login, registration, reset-password, terms
    houses/                       Shared house details and owner house/room forms
    owner/                        Owner dashboard, rooms, and management hub
    tenant/                       Tenant dashboard, room discovery, bookings, payments
    shared/                       Splash, auth routing, profile, and profile editing
  services/                       Supabase and Midtrans business/data operations
supabase/
  migrations/                     Versioned PostgreSQL schema and RLS migrations
  functions/midtrans-payment/     Deno Edge Function for payment operations
test/                             Flutter widget and utility tests
android/, ios/, web/, macos/,
linux/, windows/                 Flutter platform runners
assets/                           Icons and app image assets
```

The project also contains `build/`, `.dart_tool/`, and platform build caches.
These are generated and should not be edited as source.

## Main-domain models

| Model | Purpose |
| --- | --- |
| `UserModel` | Public profile, role, phone, avatar, and auth linkage |
| `HouseModel` | Boarding-house metadata and owner reference |
| `RoomModel` | House room number/type, price, facilities, images, and status |
| `BookingModel` | Tenant booking request and approval/cancellation/rejection state |
| `PaymentModel` | Invoice, receipt, due date, paid date, and Midtrans transaction fields |
| `ComplaintModel` | Maintenance request, category, priority, response, attachment, and status |

JSON factories accept nullable database fields and fall back to safe enum or
empty values. `copyWith` and equality implementations make models convenient
for immutable UI state.

## Service catalog

| Service | Responsibility |
| --- | --- |
| `AuthService` | Sign-up, sign-in, sign-out, profile loading/update, password recovery, account deletion |
| `UserService` | Admin user lookup, creation, update, role/avatar changes, deletion |
| `HouseService` | House queries and owner/admin CRUD |
| `RoomService` | Room queries and owner/admin CRUD/status changes |
| `BookingService` | Booking creation, role-specific queries, status updates, streams, cancellation policy |
| `PaymentService` | Invoice CRUD, user/owner/admin reads, receipt submission, Midtrans coordination |
| `ComplaintService` | Complaint CRUD, role-specific queries, status/response updates, streams, deletion rules |
| `StorageService` | Public and private file uploads, signed private URLs, avatar cleanup |
| `MidtransService` | Invokes the `midtrans-payment` Edge Function for charge/status/cancel |

Services normalize Supabase/PostgREST failures into `ServiceException` or
`AuthAppException`. UI code can catch `AppException` and present `message`.
`ValidationException` represents a client-side or domain-policy violation.

## Core workflows

### Registration and profile creation

Registration sends `name`, `phone`, and a selected role as auth metadata.
The `handle_new_user` database trigger creates the matching row in
`public.users`. Account deletion removes the public profile; the
`handle_user_deleted` trigger also deletes the linked Auth user.

### Booking lifecycle

```mermaid
stateDiagram-v2
    [*] --> pending: Tenant submits
    pending --> approved: Owner approves
    pending --> rejected: Owner rejects
    pending --> cancelled: Tenant cancels or owner cancels
    approved --> cancelled: Allowed tenant cancellation
    approved --> rejected: Owner action
    approved --> [*]: Finished tenancy
```

Approving a booking sets the room to `occupied`. Rejecting or cancelling an
approved booking sets it back to `available`. Tenant cancellation is guarded
both in the app and database: it is blocked during the first 30 days and
7–14 days before month end.

### Payment lifecycle

Invoices are created with `pending` status. The app derives `overdue` for a
pending invoice past its due date even though the database status may still be
`pending`; the migration also includes `update_overdue_payments()`. Booking
approval creates the initial invoice, and a daily Supabase `pg_cron` job creates
the next invoice seven days before its monthly due date. Owners can delete
pending or overdue invoices.

Tenants can submit a private receipt image. Owners can mark manual payments
paid or pending/overdue/cancelled. Digital GoPay payment setup stores an order,
transaction ID, QR URL, and deeplink in the payment row through the Edge
Function.

### Complaint lifecycle

```mermaid
stateDiagram-v2
    [*] --> pending: Tenant submits
    pending --> in_progress: Owner starts work
    in_progress --> resolved: Owner resolves
    pending --> rejected: Owner rejects
    in_progress --> rejected: Owner rejects
    resolved --> [*]
    rejected --> [*]
```

Tenants may edit submitted complaints and delete only `pending` or `rejected`
records. Owners update status and response. Database policies repeat these
restrictions.

## Supabase Storage

| Bucket | Visibility | Stored data |
| --- | --- | --- |
| `room-images` | Public | House and room photos |
| `avatars` | Public | Profile images, with a fallback to `room-images/avatars` |
| `payment-receipts` | Private | Tenant manual-transfer proof |
| `complaint-attachments` | Private | Tenant complaint images |

Private receipt and complaint values in the database are object paths, not
public URLs. `StorageService.createSignedUrl` converts those paths to temporary
URLs for authorized users. Image names are constrained to expected prefixes,
extensions, and sizes of JPG/JPEG/PNG/WebP.
