-- Protect the billing and privilege columns on public.users from self-service
-- edits.
--
-- Found during the November 2026 iOS pre-submission audit. The only UPDATE
-- policy on public.users is "Users update own profile" (auth.uid() = id) and
-- the `authenticated` role holds UPDATE on every column, so a signed-in user
-- can PATCH their own row through PostgREST and set, for example,
-- `legacy_free = true` (which the event-creation trigger honours as a free
-- entitlement) or `subscription_tier = 'elite'`. Both the website and the iOS
-- app ship the anon key and a user JWT, so no client change can close this.
--
-- This trigger rejects a change to those columns when the request comes from
-- an end-user session (the `authenticated` or `anon` role). Everything that
-- legitimately writes them is unaffected:
--   - the website's server and the Edge Functions use the service role;
--   - `sync_subscription_to_users` fires from writes to public.subscriptions,
--     which end users cannot make (that table has no INSERT/UPDATE policy);
--   - the SQL editor and migrations run without a request role.
--
-- What end users still change on their own row, and must keep working:
--   - `full_name` (iOS Edit Profile),
--   - `analytics_consent` / `analytics_consent_at` (website banner, iOS toggle),
--   - attribution columns written by the website.
--
-- STATUS: applied to STAGING (zpqjbnwtntnuixhtayve) on 2026-11-27 and verified
-- there. NOT applied to production: review it against the website's checkout
-- on staging first, then apply to ivjqqoaumqjmnzwckzfb. Safe to re-run.

create or replace function public.protect_user_billing_columns()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  -- Only end-user sessions are restricted.
  if coalesce(auth.role(), '') not in ('authenticated', 'anon') then
    return new;
  end if;

  if new.legacy_free is distinct from old.legacy_free
     or new.is_owner is distinct from old.is_owner
     or new.subscription_tier is distinct from old.subscription_tier
     or new.subscription_status is distinct from old.subscription_status
     or new.stripe_customer_id is distinct from old.stripe_customer_id
  then
    raise exception 'This account field can only be changed by the server.'
      using errcode = '42501';
  end if;

  return new;
end;
$$;

revoke all on function public.protect_user_billing_columns() from public, anon, authenticated;

drop trigger if exists trg_protect_user_billing_columns on public.users;
create trigger trg_protect_user_billing_columns
  before update on public.users
  for each row
  execute function public.protect_user_billing_columns();

comment on function public.protect_user_billing_columns() is
  'Blocks end-user sessions from changing billing/privilege columns on their own users row.';
