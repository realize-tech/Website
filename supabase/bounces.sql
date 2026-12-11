-- Records what happened to each welcome email, so dead addresses are known before a launch email goes out.
-- Resend calls public.resend_event (a webhook) when an email is delivered, bounces, or is marked as spam.
-- Run this whole file once in the Supabase SQL editor. It needs one Vault secret, the webhook's signing secret:
--   select vault.create_secret('whsec_your_secret_here', 'resend_webhook_secret');
-- Until that secret exists every call is refused, so nothing can be marked.

alter table public.waitlist
  add column if not exists delivered_at timestamptz,
  add column if not exists bounced_at timestamptz,
  add column if not exists bounce_reason text;

-- Visitors may still only add a row, and now only its three own fields: the delivery columns are not theirs to set.
revoke insert on public.waitlist from anon;
grant insert (email, source, referrer) on public.waitlist to anon;

-- The single unnamed json argument makes the API pass the request body through untouched, which the signature
-- check needs: Resend signs "<id>.<timestamp>.<body>" with HMAC-SHA256 (the Svix scheme).
create or replace function public.resend_event(json)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  head json := nullif(current_setting('request.headers', true), '')::json;
  secret text;
  want text;
  kind text := $1 ->> 'type';
  addrs text[];
begin
  select decrypted_secret into secret from vault.decrypted_secrets where name = 'resend_webhook_secret' limit 1;
  if secret is null or head is null or head ->> 'svix-id' is null or head ->> 'svix-signature' is null
     or coalesce(head ->> 'svix-timestamp', '') !~ '^\d{9,11}$'
     or abs(extract(epoch from now()) - (head ->> 'svix-timestamp')::bigint) > 300 then
    raise insufficient_privilege using message = 'not a signed Resend event';
  end if;
  want := 'v1,' || encode(extensions.hmac(
            convert_to((head ->> 'svix-id') || '.' || (head ->> 'svix-timestamp') || '.' || $1::text, 'utf8'),
            decode(regexp_replace(secret, '^whsec_', ''), 'base64'), 'sha256'), 'base64');
  if not exists (select 1 from regexp_split_to_table(head ->> 'svix-signature', '\s+') s where s = want) then
    raise insufficient_privilege using message = 'not a signed Resend event';
  end if;

  select array_agg(lower(a)) into addrs from json_array_elements_text($1 -> 'data' -> 'to') a;
  if addrs is null then return; end if;
  if kind = 'email.delivered' then
    update public.waitlist set delivered_at = coalesce(delivered_at, now()) where lower(email) = any (addrs);
  elsif kind = 'email.bounced' then
    update public.waitlist set bounced_at = now(),
      bounce_reason = left(coalesce($1 -> 'data' -> 'bounce' ->> 'message', $1 -> 'data' -> 'bounce' ->> 'type', 'bounced'), 300)
      where lower(email) = any (addrs);
  elsif kind = 'email.complained' then
    update public.waitlist set bounced_at = now(), bounce_reason = 'marked as spam' where lower(email) = any (addrs);
  end if;
end;
$fn$;

revoke all on function public.resend_event(json) from public, authenticated;
grant execute on function public.resend_event(json) to anon;
notify pgrst, 'reload schema';

-- Addresses that are safe to write to:
--   select email from public.waitlist where bounced_at is null order by created_at;
