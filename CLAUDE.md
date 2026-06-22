# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Status

Pre-implementation. Only PRD exists. See `PRD.md` for full spec.

## Stack

| Layer | Choice |
|---|---|
| Framework | Next.js 14 (App Router, TypeScript) |
| Database + Auth | Supabase (Postgres, RLS, Auth) |
| UI | Shadcn UI + Tailwind CSS |
| Charts | Recharts |
| Forms | React Hook Form + Zod |
| Server State | TanStack Query (React Query v5) |

## Commands

Once scaffolded (standard Next.js):

```bash
npm run dev        # dev server
npm run build      # production build
npm run lint       # ESLint
npm run type-check # tsc --noEmit
```

## App Router Structure

```
app/
├── (auth)/login | signup
├── (app)/
│   ├── layout.tsx          # sidebar nav + auth guard
│   ├── dashboard/          # account cards + recent transactions
│   ├── transactions/       # paginated list, add/edit, CSV import
│   ├── accounts/           # account management
│   ├── reports/            # Recharts dashboard
│   ├── categories/         # admin only
│   └── settings/household | profile
└── invite/[token]/         # public invite acceptance
```

## Data Model Summary

Five core tables, all scoped to `household_id`:
- `households` — workspace, one per group
- `household_members` — user↔household join with `role` (`admin`|`member`)
- `invites` — pending email invites with expiring token
- `accounts` — financial accounts (`bank`|`credit_card`|`cash`|`savings`|`investment`), `ownership` (`shared`|`personal`)
- `categories` — seeded defaults + custom, have `color` and `icon` (Lucide name)
- `transactions` — `type` (`income`|`expense`|`transfer`), `amount` always positive, `logged_by` auto-set

## RLS Pattern

Every table uses this pattern — never bypass it:

```sql
USING (
  household_id IN (
    SELECT household_id FROM household_members WHERE user_id = auth.uid()
  )
)
```

Admin-only mutations (member management, category delete) need a second policy checking `role = 'admin'`.

## Key Constraints

- User belongs to exactly one household
- `admin` role: 1 per household, full access including others' transactions
- `member` role: can only edit/delete own transactions
- Personal accounts visible to creator + admin only
- USD only (v1), no bank sync (CSV import only), no recurring auto-generation
- Transfers between household accounts should capture both source + destination accounts (open question in PRD — lean yes for balance accuracy)
- Soft-delete transactions (`deleted_at`) recommended over hard-delete

## UI Conventions

- Desktop-first; sidebar nav; wide tables
- Optimistic updates via TanStack Query mutations with rollback on error
- Every list needs meaningful empty state + CTA
- Color palette: 12 fixed colors for categories/accounts (user picks from swatches)
- Shadcn components: `Table`, `Card`, `Dialog`, `Sheet`, `Select`, `DatePicker`, `Command`, `Chart`
