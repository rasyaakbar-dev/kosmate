# Architecture and Security

## Architecture

KosMate uses a lightweight Model-Service-Screen architecture:

```text
Screen / StatefulWidget
        |
        v
Service (single-purpose data and business operations)
        |
        v
SupabaseClient / Supabase Auth / Supabase Storage
```

There is no Bloc, Riverpod, Redux, or generated state-management layer.
Ephemeral state is held by `StatefulWidget` widgets and `setState`; live
Supabase streams are used for a few continuously changing lists.

`ServiceLocator` is a singleton registry. `sl` is the application shortcut:

```dart
final houses = await sl.house.getHousesByOwner(ownerId);
```

Services accept an optional `SupabaseClient`, which allows tests or alternate
clients to replace the global instance.

## Screen organization

Each role has a top-level main screen and bottom navigation:

- `AdminMainScreen`: dashboard, users, houses, profile
- `OwnerMainScreen`: home, rooms, management hub, profile
- `TenantMainScreen`: home, room explorer, payments, profile

Shared screens handle login, registration, splash, auth routing, profile, and
password recovery. Feature directories contain widgets dedicated to that role
or workflow.

## Database security model

Postgres RLS is enabled for `users`, `house`, `room`, `booking`, `payment`, and
`complaint`. The app does not rely on UI restrictions as the only authorization
boundary.

### Profile security

- Every authenticated user can view public profile rows.
- Users can update or delete only their own profile.
- Admin users can manage all profiles.
- A profile trigger prevents changing identifiers, email, role, and
  `created_at` through a normal user update.

### House and room security

- Authenticated users can view houses and rooms.
- Owners may manage houses they own.
- Owners may manage rooms belonging to those houses.
- Admin users have platform-wide access.

### Booking security

- Tenants can create pending bookings for themselves and read/cancel their
  bookings.
- Owners can read and update bookings for rooms in owned houses.
- Admin users can manage every booking.
- Update triggers limit tenant and owner field changes and enforce cancellation
  rules.

### Payment security

- Tenants can read their own payments and submit a receipt for pending
  payments.
- Owners can read/create/update/delete payments for rooms they own.
- Admin users have platform-wide access.
- Update triggers restrict which fields each role may change.

### Complaint security

- Tenants can create, read, update, and delete their complaints within status
  constraints.
- Owners can read and respond to or delete complaints for rooms they own.
- Admin users have platform-wide access.
- Update triggers prevent tenants from changing status or owner responses.

## Storage security

The initial migration creates public and private buckets. Hardening migrations
make private receipts and complaint attachments private and replace stored
public URLs with object paths. RLS policies require the requester to be:

- the tenant who owns a receipt or complaint,
- the owner of the related room,
- or an admin.

House and room images remain public; avatars are public. `StorageService`
validates private paths before creating signed URLs and limits image extensions.

## Password and deep-link recovery

The app sends Supabase password recovery mail with
`kosmate://reset-password`. Android and iOS are configured for the `kosmate`
URL scheme. The app auth stream receives `passwordRecovery`, removes the
navigation stack, and opens `ResetPasswordScreen`.

Supabase redirect allow lists must include the `kosmate://reset-password`
redirect for password recovery to work outside local development.

## Midtrans security

The Flutter app does not contain a Midtrans server key. The Edge Function:

1. verifies the Supabase bearer token;
2. verifies that the payment belongs to the authenticated tenant;
3. verifies that the payment is pending;
4. validates `MIDTRANS_SERVER_KEY`, base URL, and required service secrets;
5. calls Midtrans using HTTP Basic authentication;
6. writes provider fields and final status back to Postgres with the service role.

The permitted provider base URLs are the sandbox and production Core API
endpoints. CORS is intentionally limited to POST and preflight requests.

## Account deletion caveat

Deleting an account through the app deletes the public profile. Cascades and
the auth-deletion trigger remove linked records according to database
foreign keys. The UI explicitly warns that this does not apply the booking
cancellation policy, cancel an external Midtrans transaction, or ensure that
an approved room becomes available. Active tenancies should be resolved first.
