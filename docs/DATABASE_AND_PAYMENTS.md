# Database and Payment Reference

## Schema

The initial migration defines PostgreSQL enums and six application tables.
Booking, payment, and complaint rows reference tenants and rooms; houses
reference owners; rooms reference houses.

```mermaid
erDiagram
    USERS ||--o{ HOUSE : owns
    USERS ||--o{ BOOKING : requests
    USERS ||--o{ PAYMENT : pays
    USERS ||--o{ COMPLAINT : files
    HOUSE ||--|{ ROOM : contains
    ROOM ||--o{ BOOKING : reserved_for
    ROOM ||--o{ PAYMENT : billed_for
    ROOM ||--o{ COMPLAINT : concerns
```

## Tables

| Table | Key columns |
| --- | --- |
| `users` | `user_id`, `auth_id`, `name`, `email`, `phone`, `role`, `avatar_url` |
| `house` | `house_id`, `owner_id`, `house_name`, `house_address`, `description`, `thumbnail_url` |
| `room` | `room_id`, `house_id`, `room_number`, `room_type`, `price`, `facilities`, `image_urls`, `status` |
| `booking` | `booking_id`, `user_id`, `room_id`, `request_date`, `status`, `notes` |
| `payment` | `payment_id`, `user_id`, `room_id`, `amount`, `due_date`, `status`, `paid_date`, `receipt_url`, Midtrans fields |
| `monthly_invoice_schedule` | `booking_id`, `next_due_date`, `is_active`, `created_at` |
| `complaint` | `complaint_id`, `user_id`, `room_id`, `category`, `title`, `description`, `priority`, `date`, `response`, `attachment_url`, `status` |

## Enum values

| Enum | Values |
| --- | --- |
| `user_role` | `admin`, `owner`, `tenant` |
| `room_status` | `available`, `occupied`, `maintenance`, `unavailable` |
| `booking_status` | `pending`, `approved`, `rejected`, `cancelled` |
| `payment_status` | `pending`, `paid`, `overdue`, `cancelled` |
| `complaint_category` | `maintenance`, `cleanliness`, `noise`, `security`, `other` |
| `complaint_priority` | `low`, `medium`, `high`, `urgent` |
| `complaint_status` | `pending`, `in_progress`, `resolved`, `rejected` |

## Database automation

- `handle_new_user` creates a public profile after Supabase Auth creates a user.
- `handle_user_deleted` removes the Auth user after a public profile is deleted.
- `handle_booking_status_change` changes room occupancy when a booking is
  approved, cancelled, or rejected, creates the initial invoice, and starts or
  stops that booking's monthly invoice schedule. The invoice migration also
  reconciles room occupancy for bookings that were already approved.
- `generate_monthly_invoices` creates each next invoice seven days before its
  due date. Due dates advance by one month from the previous due date, and
  unpaid invoices do not stop later invoices from being issued. The amount
  uses the room's current rent when the invoice is generated.
- `update_overdue_payments` changes pending invoices to overdue after due date.
- Authorization guards prevent protected profile fields and role-specific
  fields from being changed outside allowed operations.

Foreign-key indexes exist for owner, tenant, room, and house lookups.

## Migration order

Apply migrations in timestamp order:

1. `20261124000000_initial_schema.sql`
2. `20261124120000_authorization_hardening.sql`
3. `20261124130000_advisor_lint_fixes.sql`
4. `20261127181000_tenant_complaint_deletion.sql`
5. `20261130102800_room_number_uniqueness.sql`
6. `20261130104500_monthly_invoices_and_owner_deletion.sql`

The migrations are intended to be idempotent enough for existing instances:
the initial migration includes guarded Midtrans column additions and the
hardening migration normalizes legacy private-storage URLs.

## Manual and Midtrans payments

Manual transfers use private `payment-receipts` object paths:

```text
payment_<paymentId>_<timestamp>_<counter>.jpg|jpeg|png|webp
```

The tenant uploads proof, and the owner verifies or changes payment status.
The model derives `overdue` locally when a pending invoice is past due.
Owners can delete pending or overdue invoices from the owner payments list;
paid invoices are not eligible for deletion.

The current Edge Function creates a GoPay charge, not a separate generic QRIS
charge. Midtrans can return:

- `transaction_id`;
- `payment_type`;
- a generated QR-code action URL;
- a GoPay deeplink action URL.

## Midtrans edge flow

```mermaid
sequenceDiagram
    participant App as Flutter
    participant EF as Edge Function
    participant DB as Supabase DB
    participant MT as Midtrans

    App->>EF: POST charge/status/cancel
    EF->>DB: Validate auth profile
    EF->>DB: Validate payment ownership/status
    EF->>MT: Authenticated charge/status/cancel call
    MT-->>EF: Transaction response
    EF->>DB: Store transaction or final status
    EF-->>App: Updated payment or error
```

For `charge`, the function claims the payment with `order_id` before calling
Midtrans. The unique order ID format is:

```text
KOSMATE-INV-<paymentId>-<random UUID>
```

If the provider charge fails, the order ID claim is reverted. Repeated charge
requests reuse an existing QR/deeplink. `status` queries settlement/capture
and marks the invoice paid. Expired, cancelled, or denied transactions clear
provider fields so a new transaction can be created.
