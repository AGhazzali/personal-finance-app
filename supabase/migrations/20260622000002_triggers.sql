-- Auto-create household + admin membership on signup
-- Reads household_name from raw_user_meta_data (set during signup)
-- Also handles invite_token to link existing user to an existing household

create or replace function handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_household_id uuid;
  v_invite_token text;
  v_invite record;
begin
  v_invite_token := new.raw_user_meta_data->>'invite_token';

  if v_invite_token is not null then
    -- Accept invite flow: link user to existing household
    select i.*, hm.household_id as hh_id
      into v_invite
      from invites i
      where i.token = v_invite_token
        and i.accepted_at is null
        and i.expires_at > now()
      limit 1;

    if v_invite is not null then
      insert into household_members (household_id, user_id, role)
        values (v_invite.household_id, new.id, 'member');

      update invites set accepted_at = now() where token = v_invite_token;
    end if;

  else
    -- Normal signup: create household + make user admin
    insert into households (name, created_by)
      values (
        coalesce(new.raw_user_meta_data->>'household_name', 'My Household'),
        new.id
      )
      returning id into v_household_id;

    insert into household_members (household_id, user_id, role)
      values (v_household_id, new.id, 'admin');

    -- Seed default categories
    perform seed_default_categories(v_household_id);
  end if;

  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure handle_new_user();
