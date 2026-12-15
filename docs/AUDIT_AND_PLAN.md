# NEXORA Android: backend audit and implementation plan

Audit of the NEXORA backend (`BondByte/ERP`, Next.js 16) that the app is
built against, and the status of each phase. Paths below refer to the ERP repo.

## 1. Audit findings that shaped the app

**Authentication is cookie-based, not bearer-token.** `getAuthContext()` reads
the `erp_access_token` cookie (15-minute JWT). `erp_refresh_token` (30 days,
opaque, rotating) is scoped to `/api/auth` and exchanged at
`POST /api/auth/refresh`. The app therefore uses a persistent cookie jar and
needs **no backend change**. Login error codes: `INVALID_CREDENTIALS`,
`ACCOUNT_LOCKED`, `ACCOUNT_NOT_VERIFIED`, `ACCOUNT_DISABLED`,
`WORKSPACE_INACTIVE`, `SUBSCRIPTION_EXPIRED`; protected routes add
`SESSION_EXPIRED` and `PASSWORD_CHANGE_REQUIRED`.

**OTP.** It is used for registration verification (`verify-otp`, keyed by
`businessId`, returned only by `register`) and for password reset
(`forgot-password` → 6-digit code → `reset-password`). Login itself has no OTP
step. The app implements the reset flow. Workspace sign-up stays on the web
(public sign-up creates an ERP workspace and is an owner task).

**One response envelope.** `{ success, data, message }` or
`{ success: false, message, code, errors }`, where `errors` holds Zod issues.
Decimal128 values are serialized as decimal strings by `serializeDoc`.

**Generic engines.** One mobile screen per engine covers whole families:

| Engine | Endpoints | Mobile screens |
|---|---|---|
| Documents (11 types) | `/api/documents/:docType[/:id[/transition\|/convert]]` | list, detail (lines, GST split, related docs, workflow actions from `availableTransitions`), create draft |
| Masters (~45 resources) | `/api/masters/:resource[/:id]` | list, read-only detail, searchable pickers |
| Payments | `/api/payments/:type[/:id\|/outstanding]` | list, detail, record with allocation, cancel |
| Reports | `/api/reports`, `/api/reports/:key` | catalog, generic viewer (Trial Balance, P&L, GL, stock summary, registers, GST HSN…) |
| Approvals | `/api/approvals/queue\|counts\|:id\|:id/decide\|comments\|resubmit\|withdraw` | dashboard, queues by scope/status, detail with timeline, rounds, comments, actions |
| Notifications | `GET/POST /api/notifications` | bell in Home's header (unread badge) → center with mark read / mark all, deep links |
| Payroll | `/api/hr/payroll[/:id[/pdf]]`, `/api/hr/payslips/:id/pdf` | Payroll tab (HRMS): runs with totals, run detail with every payslip and PDFs; employees see their own payslips. Approve / disburse / rollback stay on the web |
| Analytics | `/api/analytics/dashboard?period=` | Home "Business pulse" for ERP (KPIs, charts, insights) |
| HR dashboard | `/api/hr/dashboard` (`hr-dashboard.view`) | Home "People pulse" for HRMS: headcount, attendance today, pending leave / claims / corrections, latest payroll, trend, departments, celebrations |
| HR self-service | `/api/hr/self/**` | workspace, punch, attendance calendar, leave apply/withdraw, payslip PDFs, claims, advances, team leave decisions |

**Permissions and products.** The app mirrors `products.ts`: `hr-*` modules are
HRMS; `users`, `roles`, `audit-logs`, `settings`, `storage`, `approvals` and
`approval-groups` are core (the code includes `approvals` and
`approval-groups`, which DEVELOPMENT_GUIDE.md doesn't list); everything else is
ERP. The Owner's `*` is limited to the products bought. Business Pulse is
gated on `analytics.view`, like the web route.

**Notifications** are in-app only (`Notification` model, kinds
`APPROVAL_PENDING`, `APPROVAL_DECIDED`, `APPROVAL_COMMENT`; `href` such as
`/approvals/queue?open=<id>`). The backend has no push provider or device-token
registry, so the app polls the badge counts (every 60 s while foregrounded, and
on resume) rather than claiming push.

## 2. Things the backend does not offer (not faked in the app)

- **Business / branch switching.** A login belongs to one workspace, and the
  token carries `branchIds`/`warehouseIds` with no switch endpoint. Home shows
  the workspace and financial year read-only.
- **Cash & bank balance KPI.** The dashboard has receipts/payments for the
  period, receivables, payables and stock value, but no balance figure. The
  Trial Balance / General Ledger reports are available instead.
- **Approval attachments.** Approval requests carry `details` and comments,
  not files. Claim bills are uploaded on the web.
- **Document pricing preview.** The server prices a document on save (no
  quote endpoint for documents), so the create form saves a **draft** and the
  user reviews the server's totals before posting.
- **Barcode lookup.** There is no server barcode search. Like the web POS, the
  scanner matches item code via search, then variant SKU / barcode across the
  item master (capped at 2,000 items).

## 3. Phase status

| Phase | Status |
|---|---|
| 1 Audit | Done (this document) |
| 2 Design system | Done: tokens, Inter type scale, buttons, fields, cards, badges, chips, sheets, skeleton / empty / error states, charts |
| 3 Foundation | Done: package `com.bondbyte.nexora`, minSdk 26, router with auth guard, encrypted cookie session, API client with single-flight refresh, deep-link mapping |
| 4 Core screens | Done: splash, onboarding, sign-in, forgot / reset / change password, server, home, notifications, profile |
| 5 Approvals | Done: all scopes and statuses, counts, detail, stage timeline, rounds, comments, approve / reject / send back / resubmit / withdraw, record → approval lookup |
| 6 ERP | Done for mobile scope: 11 documents (list / detail / workflow / convert / draft create / delete draft), masters, receipts and payments (+allocation, cancel), reports, stock on hand / low stock, barcode scan, POS counter bills |
| 7 HRMS | Self-service done (workspace, punch, attendance, leave, payslips, claims, advances, team leave). HR-admin masters are browsable read-only |
| 8 Testing | `flutter analyze` clean (strict casts); 35 unit and widget tests (money, permissions, deep links, DTOs, API client refresh / errors / held, approval actions, login validation) |
| 9 Release | App name, adaptive icon, splash, versioning, signing via `key.properties`, HTTPS-only release |

## 4. Next increments (backend already supports them)

1. POS register (open/close shift, cart via `/api/pos/quote`, split payment `/api/pos/orders`).
2. HR admin workflows: daily attendance marking, leave approvals for HR (`/api/hr/leaves`), attendance corrections, payroll run review / approve / disburse (`/api/hr/payroll/**`), F&F, loans and claims settlement.
3. Attendance correction requests from self-service (`/api/hr/self/attendance-requests`).
4. Master create/edit forms (the resource schemas are generic; held-for-approval writes return 202).
5. Journal vouchers list (`/api/vouchers`), stock transfers (`/api/stock-transfer-requests`).
6. Push notifications: add an FCM device-token endpoint and send on `notify()` in `src/lib/approvals/service.ts`.
