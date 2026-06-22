# PRD: Household Personal Finance App

**Version:** 1.0  
**Date:** 2026-06-22  
**Status:** Draft

---

## 1. Overview

### Problem
Households struggle to track shared finances — who spent what, on which account, against which budget — because most tools are built for individuals, not families or roommates.

### Solution
A desktop-first web app where a household (up to 5 members) tracks income, expenses, and account balances together, with role-based access and shared reporting.

### Tech Stack
| Layer | Choice |
|---|---|
| Framework | Next.js 14 (App Router, TypeScript) |
| Database + Auth | Supabase (Postgres, RLS, Auth) |
| UI Components | Shadcn UI + Tailwind CSS |
| Charts | Recharts |
| Forms | React Hook Form + Zod |
| Server State | TanStack Query (React Query v5) |

---

## 2. User Personas

### 2.1 Household Admin
- Creates the household workspace on signup
- Invites and removes members
- Manages categories and shared accounts
- Full read/write access to all data

### 2.2 Household Member
- Invited via email, joins existing workspace
- Logs their own transactions
- Views all household transactions and reports
- Cannot manage members or delete others' transactions

---

## 3. Core Features — v1

### 3.1 Auth & Household Workspace

**Goals:** Secure multi-user access scoped to a single household.

**Requirements:**
- Sign up with email/password or magic link (Supabase Auth)
- On first signup: create a household workspace (name it, e.g. "The Smiths")
- Invite up to 4 additional members by email
- Invitees receive email link → accept → join household
- Roles: `admin` (1 per household) and `member`
- Admin can revoke member access
- A user belongs to exactly one household

**Out of scope:** OAuth providers (Google/GitHub) — v2.

---

### 3.2 Accounts

**Goals:** Represent all financial accounts in one place.

**Requirements:**
- Add / edit / delete accounts
- Account fields:
  - Name (e.g. "Chase Checking")
  - Type: `bank` | `credit_card` | `cash` | `savings` | `investment`
  - Starting balance
  - Currency (USD only in v1)
  - Ownership: `shared` (visible to all) or `personal` (visible to creator + admin)
- Dashboard shows all accounts with current balance (computed from starting balance + transactions)
- Color-coded account cards (admin picks color)

---

### 3.3 Transaction Tracking

**Goals:** Log every dollar in and out with enough detail to be useful.

**Transaction fields:**
| Field | Type | Notes |
|---|---|---|
| Amount | Decimal | Absolute value; type determines sign |
| Type | Enum | `income` / `expense` / `transfer` |
| Date | Date | Defaults to today |
| Account | FK | Required |
| Category | FK | Required for expense/income; optional for transfer |
| Merchant / Description | Text | Free text |
| Note | Text | Optional |
| Is Recurring | Boolean | Flag only — no auto-creation in v1 |
| Logged By | FK → user | Auto-set |

**Category management:**
- Default categories seeded per household on creation (Food, Transport, Housing, Entertainment, Health, Income, etc.)
- Admin can add / rename / delete custom categories
- Categories have name, color, and icon (Lucide icon name)

**Transaction list:**
- Paginated table with filter by: date range, account, category, type, member
- Inline edit and delete (own transactions; admin can edit/delete any)
- Bulk import via CSV (column mapping UI)

---

### 3.4 Reports & Charts

**Goals:** Answer "where did our money go?" without spreadsheets.

**Reports included in v1:**

| Report | Chart Type | Description |
|---|---|---|
| Monthly Spending by Category | Pie + Bar | Breakdown for selected month |
| Income vs. Expense Over Time | Dual-line chart | Last 12 months |
| Net Worth Trend | Area chart | (sum of all account balances) over time |
| Per-Account Balance History | Line chart | Balance over last 6 months |
| Top Merchants | Horizontal bar | Top 10 merchants by spend, current month |

**Filters:** date range picker, member selector (all or specific member).

**Export:** Download filtered transaction list as CSV.

---

## 4. Data Model

### Tables

```sql
-- Households
households (
  id          uuid PK,
  name        text NOT NULL,
  created_by  uuid FK → auth.users,
  created_at  timestamptz DEFAULT now()
)

-- Household membership + roles
household_members (
  id            uuid PK,
  household_id  uuid FK → households,
  user_id       uuid FK → auth.users,
  role          text CHECK (role IN ('admin','member')),
  joined_at     timestamptz DEFAULT now(),
  UNIQUE (household_id, user_id)
)

-- Invites (pending)
invites (
  id            uuid PK,
  household_id  uuid FK → households,
  email         text NOT NULL,
  token         text UNIQUE NOT NULL,
  invited_by    uuid FK → auth.users,
  accepted_at   timestamptz,
  expires_at    timestamptz,
  created_at    timestamptz DEFAULT now()
)

-- Financial accounts
accounts (
  id              uuid PK,
  household_id    uuid FK → households,
  created_by      uuid FK → auth.users,
  name            text NOT NULL,
  type            text CHECK (type IN ('bank','credit_card','cash','savings','investment')),
  starting_balance numeric(12,2) DEFAULT 0,
  currency        text DEFAULT 'USD',
  color           text,
  ownership       text CHECK (ownership IN ('shared','personal')) DEFAULT 'shared',
  created_at      timestamptz DEFAULT now()
)

-- Categories
categories (
  id            uuid PK,
  household_id  uuid FK → households,
  name          text NOT NULL,
  color         text,
  icon          text,
  is_default    boolean DEFAULT false,
  created_at    timestamptz DEFAULT now()
)

-- Transactions
transactions (
  id              uuid PK,
  household_id    uuid FK → households,
  account_id      uuid FK → accounts,
  category_id     uuid FK → categories,
  logged_by       uuid FK → auth.users,
  amount          numeric(12,2) NOT NULL,
  type            text CHECK (type IN ('income','expense','transfer')),
  date            date NOT NULL,
  merchant        text,
  note            text,
  is_recurring    boolean DEFAULT false,
  created_at      timestamptz DEFAULT now()
)
```

### Row Level Security Strategy
Every table has RLS enabled. Core policy pattern:

```sql
-- User can only access rows where household_id matches their household
CREATE POLICY "household_member_access" ON transactions
  USING (
    household_id IN (
      SELECT household_id FROM household_members WHERE user_id = auth.uid()
    )
  );
```

Same pattern applies to `accounts`, `categories`, `invites`. `household_members` itself uses a self-join policy.

---

## 5. Page Structure (App Router)

```
app/
├── (auth)/
│   ├── login/
│   └── signup/
├── (app)/
│   ├── layout.tsx          ← sidebar nav + auth guard
│   ├── dashboard/          ← account cards + recent transactions
│   ├── transactions/       ← full transaction list + add/edit
│   ├── accounts/           ← account management
│   ├── reports/            ← charts dashboard
│   ├── categories/         ← category management (admin)
│   └── settings/
│       ├── household/      ← member management, invites (admin)
│       └── profile/        ← personal settings
├── invite/[token]/         ← public invite acceptance page
```

---

## 6. UI / UX Principles

- **Desktop-first:** Sidebar navigation, wide tables, multi-column layouts. Mobile: responsive but secondary concern.
- **Shadcn components:** Use `Table`, `Card`, `Dialog`, `Sheet`, `Select`, `DatePicker`, `Command` (search), `Chart` wrapper.
- **Optimistic updates:** TanStack Query mutations update UI immediately; rollback on error.
- **Empty states:** Every list has a meaningful empty state with a CTA.
- **Color system:** Categories and accounts use a fixed palette of 12 colors, user picks from swatches.

---

## 7. Non-Goals (v1)

| Feature | Reason deferred |
|---|---|
| Bank sync / Plaid | Complexity + cost; CSV import covers MVP need |
| Bill reminders / push notifications | v2 |
| Multi-currency | Adds conversion complexity |
| Investment portfolio tracking | Out of scope for household budgeting |
| Mobile app / PWA | Desktop-first; revisit post-launch |
| Recurring transaction auto-generation | Flag exists in DB; automation is v2 |
| OAuth (Google, GitHub) | v2 |

---

## 8. Success Metrics (v1 Launch)

| Metric | Target |
|---|---|
| Household admin can invite + onboard all members | < 5 min end-to-end |
| Transaction log (add/edit/delete) works reliably | Zero data loss across all tested flows |
| Reports load within | < 2s on 1 year of data |
| RLS correctness | Zero cross-household data leaks in security review |
| CSV import | Successfully import standard bank export formats |

---

## 9. Open Questions

1. Should transfers between two household accounts require selecting both source and destination accounts? (Recommended: yes, for balance accuracy)
2. Soft-delete transactions or hard-delete? (Recommendation: soft-delete with `deleted_at` for auditability)
3. Should personal accounts be visible to admin by default, or opt-in?
