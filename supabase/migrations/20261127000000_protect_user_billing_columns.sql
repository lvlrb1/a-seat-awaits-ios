-- Protect the plan and privilege columns on public.users from self-service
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
-- This trigger rejects a change to legacy_free, is_owner, subscription_tier and
-- subscription_status when the request comes from an end-user session (the
-- `authenticated` or `anon` role). Everything that legitimately writes them is
-- unaffected:
--   - the website's server and the Edge Functions use the service role;
--   - `sync_subscription_to_users` fires from writes to public.subscriptions,
--     which end users cannot make (that table has no INSERT/UPDATE policy);
--   - the SQL editor and migrations run without a request role.
--
-- What end users still change on their own row, and must keep working:
--   - `full_name` (iOS Edit Profile),
--   - `analytics_consent` / `analytics_consent_at` (website banner, iOS toggle),
--   - attribution columns written by the website,
--   - `stripe_customer_id` (see below).
--
-- stripe_customer_id IS DELIBERATELY NOT GUARDED YET. The first version of
-- this migration guarded it, and a trace of the website's code showed that
-- would have broken checkout: server/api/billing/checkout.post.ts,
-- portal.post.ts and purchase-pass.post.ts each save the customer id with
-- the signed-in user's own client (`serverSupabaseClient`), nine call sites in
-- all, and they ignore the returned error. Leaving it writable is a smaller
-- hole of its own: a user who knows another customer's `cus_` id could point
-- their row at it and open that customer's billing portal. To close it, switch
-- those nine writes to `serviceClient` in the website, deploy, then add
--     or new.stripe_customer_id is distinct from old.stripe_customer_id
-- to the condition below.
--
-- STATUS: applied to STAGING (zpqjbnwtntnuixhtayve) on 2026-11-27 and verified
-- there, including a replay of the checkout and subscription-sync writes.
-- Applied to PRODUCTION (ivjqqoaumqjmnzwckzfb) the same day with the owners'
-- approval and verified there in a rolled-back transaction. Safe to re-run.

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
  'Blocks end-user sessions from changing plan/privilege columns on their own users row.';
