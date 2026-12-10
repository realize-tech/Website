-- Welcome email for new waitlist sign-ups.
-- Run this once in the Supabase SQL editor of the project `realize-website`, AFTER the two steps in the README
-- (a Resend account with realize.company verified, and its API key stored in Vault as `resend_api_key`).
-- It sends one email per new row. A repeated address never creates a row (unique index), so it never gets a second email.
-- The HTML below is a copy of email/welcome.html; if you change one, change the other and run this file again.

create extension if not exists pg_net;

create or replace function public.send_waitlist_welcome()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  api_key text;
begin
  select decrypted_secret into api_key from vault.decrypted_secrets where name = 'resend_api_key' limit 1;
  if api_key is null then
    return new;                       -- no key stored yet: keep the sign-up, send nothing
  end if;
  perform net.http_post(
    url := 'https://api.resend.com/emails',
    headers := jsonb_build_object('Authorization', 'Bearer ' || api_key, 'Content-Type', 'application/json'),
    body := jsonb_build_object(
      'from', 'Realize <hello@realize.company>',
      'to', jsonb_build_array(new.email),
      'subject', 'You''re on the Realize waitlist',
      'text', $txt$Thanks for signing up.

You're on the Realize waitlist. We're glad you reached out.

Realize reads the screws, nuts and standoffs out of your CAD, picks a real supplier part for each, and writes them back into the model.

You'll hear from us once more, when there's something you can try.

The Realize team
https://realize.company
$txt$,
      'html', $html$<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light only">
<meta name="supported-color-schemes" content="light only">
<title>You're on the Realize waitlist</title>
</head>
<body style="margin:0;padding:0;background:#ecebe8;">
<div style="display:none;max-height:0;overflow:hidden;opacity:0;">Thanks for signing up. One more email from us, when there's something to try.</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" bgcolor="#ecebe8" style="background:#ecebe8;">
<tr><td align="center" style="padding:40px 20px 48px;">
  <table role="presentation" width="560" cellpadding="0" cellspacing="0" border="0" style="width:100%;max-width:560px;">
    <tr><td style="font:600 19px/1 'Helvetica Neue',Helvetica,Arial,sans-serif;letter-spacing:-0.5px;color:#1a1917;padding:0 0 28px;">Realize</td></tr>
    <tr><td style="padding:0 0 28px;"><img src="https://realize.company/assets/email-arm.jpg" width="560" alt="A see-through drawing of a robot arm with its screws marked" style="display:block;width:100%;max-width:560px;height:auto;border:0;"></td></tr>
    <tr><td style="font:400 34px/1.05 'Helvetica Neue',Helvetica,Arial,sans-serif;letter-spacing:-1.2px;color:#1a1917;padding:0 0 18px;">Thanks for signing up.</td></tr>
    <tr><td style="font:400 16px/1.55 'Helvetica Neue',Helvetica,Arial,sans-serif;color:#1a1917;padding:0 0 14px;">You're on the Realize waitlist. We're glad you reached out.</td></tr>
    <tr><td style="font:400 16px/1.55 'Helvetica Neue',Helvetica,Arial,sans-serif;color:#55534f;padding:0 0 14px;">Realize reads the screws, nuts and standoffs out of your CAD, picks a real supplier part for each, and writes them back into the model.</td></tr>
    <tr><td style="font:400 16px/1.55 'Helvetica Neue',Helvetica,Arial,sans-serif;color:#55534f;padding:0 0 30px;">You'll hear from us once more, when there's something you can try.</td></tr>
    <tr><td style="font:400 16px/1.55 'Helvetica Neue',Helvetica,Arial,sans-serif;color:#1a1917;padding:0 0 36px;">The Realize team</td></tr>
    <tr><td style="border-top:1px solid #d3d1cc;padding:16px 0 0;font:400 11px/1.6 Menlo,Consolas,'Courier New',monospace;letter-spacing:0.4px;text-transform:uppercase;color:#8d8a85;">You got this because you joined the waitlist at <a href="https://realize.company" style="color:#8d8a85;text-decoration:underline;">realize.company</a>. If that wasn't you, ignore it and you won't hear from us again.</td></tr>
  </table>
</td></tr>
</table>
</body>
</html>
$html$
    )
  );
  return new;
exception when others then
  return new;                         -- a mail problem must never block a sign-up
end;
$fn$;

revoke all on function public.send_waitlist_welcome() from public, anon, authenticated;

drop trigger if exists waitlist_welcome on public.waitlist;
create trigger waitlist_welcome
  after insert on public.waitlist
  for each row execute function public.send_waitlist_welcome();
