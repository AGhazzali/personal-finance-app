-- Enable UUID generation
create extension if not exists "pgcrypto";

-- ============================================================
-- TABLES
-- ============================================================

create table households (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  created_by  uuid references auth.users not null,
  created_at  timestamptz not null default now()
);

create table household_members (
  id            uuid primary key default gen_random_uuid(),
  household_id  uuid references households on delete cascade not null,
  user_id       uuid references auth.users not null,
  role          text not null check (role in ('admin', 'member')),
  joined_at     timestamptz not null default now(),
  unique (household_id, user_id)
);

create table invites (
  id            uuid primary key default gen_random_uuid(),
  household_id  uuid references households on delete cascade not null,
  email         text not null,
  token         text not null unique,
  invited_by    uuid references auth.users not null,
  accepted_at   timestamptz,
  expires_at    timestamptz not null,
  created_at    timestamptz not null default now()
);

create table accounts (
  id               uuid primary key default gen_random_uuid(),
  household_id     uuid references households on delete cascade not null,
  created_by       uuid references auth.users not null,
  name             text not null,
  type             text not null check (type in ('bank', 'credit_card', 'cash', 'savings', 'investment')),
  starting_balance numeric(12, 2) not null default 0,
  currency         text not null default 'USD',
  color            text,
  ownership        text not null check (ownership in ('shared', 'personal')) default 'shared',
  created_at       timestamptz not null default now()
);

create table categories (
  id            uuid primary key default gen_random_uuid(),
  household_id  uuid references households on delete cascade not null,
  name          text not null,
  color         text,
  icon          text,
  is_default    boolean not null default false,
  created_at    timestamptz not null default now()
);

create table transactions (
  id            uuid primary key default gen_random_uuid(),
  household_id  uuid references households on delete cascade not null,
  account_id    uuid references accounts on delete restrict not null,
  category_id   uuid references categories on delete set null,
  logged_by     uuid references auth.users not null,
  amount        numeric(12, 2) not null check (amount > 0),
  type          text not null check (type in ('income', 'expense', 'transfer')),
  date          date not null,
  merchant      text,
  note          text,
  is_recurring  boolean not null default false,
  deleted_at    timestamptz,                    -- soft delete
  created_at    timestamptz not null default now()
);

-- ============================================================
-- INDEXES
-- ============================================================

create index on household_members (user_id);
create index on household_members (household_id);
create index on transactions (household_id, date desc);
create index on transactions (account_id);
create index on transactions (category_id);
create index on invites (token);
create index on invites (email);

-- ============================================================
-- HELPER: get current user's household_id
-- ============================================================

create or replace function get_my_household_id()
returns uuid
language sql
stable
security definer
as $$
  select household_id
  from household_members
  where user_id = auth.uid()
  limit 1
$$;

-- ============================================================
-- RLS
-- ============================================================

alter table households        enable row level security;
alter table household_members enable row level security;
alter table invites            enable row level security;
alter table accounts          enable row level security;
alter table categories        enable row level security;
alter table transactions      enable row level security;

-- households
create policy "member_select_household" on households
  for select using (id = get_my_household_id());

create policy "admin_update_household" on households
  for update using (
    id = get_my_household_id()
    and exists (
      select 1 from household_members
      where household_id = households.id and user_id = auth.uid() and role = 'admin'
    )
  );

-- household_members: members see own household; admin can insert/delete
create policy "member_select_members" on household_members
  for select using (household_id = get_my_household_id());

create policy "admin_insert_member" on household_members
  for insert with check (
    household_id = get_my_household_id()
    and exists (
      select 1 from household_members hm
      where hm.household_id = household_members.household_id
        and hm.user_id = auth.uid()
        and hm.role = 'admin'
    )
  );

create policy "admin_delete_member" on household_members
  for delete using (
    household_id = get_my_household_id()
    and exists (
      select 1 from household_members hm
      where hm.household_id = household_members.household_id
        and hm.user_id = auth.uid()
        and hm.role = 'admin'
    )
  );

-- Allow user to insert their own membership (used during invite acceptance)
create policy "self_join" on household_members
  for insert with check (user_id = auth.uid());

-- invites
create policy "member_select_invites" on invites
  for select using (household_id = get_my_household_id());

create policy "admin_manage_invites" on invites
  for all using (
    household_id = get_my_household_id()
    and exists (
      select 1 from household_members
      where household_id = invites.household_id and user_id = auth.uid() and role = 'admin'
    )
  );

-- Public invite lookup by token (for accept invite flow — no auth required)
create policy "public_invite_by_token" on invites
  for select using (accepted_at is null and expires_at > now());

-- accounts: shared = all members; personal = creator + admin
create policy "member_select_accounts" on accounts
  for select using (
    household_id = get_my_household_id()
    and (
      ownership = 'shared'
      or created_by = auth.uid()
      or exists (
        select 1 from household_members
        where household_id = accounts.household_id and user_id = auth.uid() and role = 'admin'
      )
    )
  );

create policy "member_insert_account" on accounts
  for insert with check (household_id = get_my_household_id());

create policy "admin_update_delete_account" on accounts
  for all using (
    household_id = get_my_household_id()
    and exists (
      select 1 from household_members
      where household_id = accounts.household_id and user_id = auth.uid() and role = 'admin'
    )
  );

-- categories
create policy "member_select_categories" on categories
  for select using (household_id = get_my_household_id());

create policy "admin_manage_categories" on categories
  for all using (
    household_id = get_my_household_id()
    and exists (
      select 1 from household_members
      where household_id = categories.household_id and user_id = auth.uid() and role = 'admin'
    )
  );

-- transactions: all members see non-deleted; members edit own; admin edits any
create policy "member_select_transactions" on transactions
  for select using (
    household_id = get_my_household_id()
    and deleted_at is null
  );

create policy "member_insert_transaction" on transactions
  for insert with check (
    household_id = get_my_household_id()
    and logged_by = auth.uid()
  );

create policy "member_update_own_transaction" on transactions
  for update using (
    household_id = get_my_household_id()
    and logged_by = auth.uid()
    and deleted_at is null
  );

create policy "admin_update_any_transaction" on transactions
  for update using (
    household_id = get_my_household_id()
    and deleted_at is null
    and exists (
      select 1 from household_members
      where household_id = transactions.household_id and user_id = auth.uid() and role = 'admin'
    )
  );

-- ============================================================
-- SEED: default categories (called after household creation)
-- ============================================================

create or replace function seed_default_categories(p_household_id uuid)
returns void
language plpgsql
security definer
as $$
begin
  insert into categories (household_id, name, color, icon, is_default) values
    (p_household_id, 'Housing',       '#6366f1', 'home',          true),
    (p_household_id, 'Food',          '#f59e0b', 'utensils',      true),
    (p_household_id, 'Transport',     '#3b82f6', 'car',           true),
    (p_household_id, 'Health',        '#10b981', 'heart-pulse',   true),
    (p_household_id, 'Entertainment', '#8b5cf6', 'tv',            true),
    (p_household_id, 'Shopping',      '#ec4899', 'shopping-bag',  true),
    (p_household_id, 'Education',     '#0ea5e9', 'book-open',     true),
    (p_household_id, 'Personal Care', '#f43f5e', 'sparkles',      true),
    (p_household_id, 'Utilities',     '#64748b', 'zap',           true),
    (p_household_id, 'Income',        '#22c55e', 'trending-up',   true),
    (p_household_id, 'Savings',       '#14b8a6', 'piggy-bank',    true),
    (p_household_id, 'Other',         '#a1a1aa', 'circle-dot',    true);
end;
$$;
