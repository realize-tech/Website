# Realize teaser landing page

One static file: `index.html`. No build step. Fonts load from Google Fonts; everything else is inline.

The live site stores sign-ups in the Supabase project `realize-website`, table `waitlist`.

With an empty `CONFIG`, the page runs in **preview mode**: the form works and shows the success state, but nothing is saved, and the footer says "Preview: sign-ups are not stored yet". That line disappears once a backend is set.

## 1. Pick a waitlist backend (edit `CONFIG` near the top of the `<script>`)

### Option A: Supabase (recommended: free, no monthly cap, you own the data)

Use a dedicated Supabase project for the waitlist.

1. Create a project at supabase.com (free tier).
2. In the SQL editor, run:

```sql
create table public.waitlist (
  id bigint generated always as identity primary key,
  email text not null check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' and length(email) <= 254),
  source text check (length(source) <= 255),
  referrer text check (length(referrer) <= 300),
  created_at timestamptz not null default now()
);
create unique index waitlist_email_key on public.waitlist (lower(email));
alter table public.waitlist enable row level security;
-- Visitors may add a row, never read, change or delete one.
revoke all on public.waitlist from anon, authenticated;
grant usage on schema public to anon;
grant insert on public.waitlist to anon;
create policy "anyone can join" on public.waitlist for insert to anon with check (true);
```

3. Project Settings → API keys: copy the **Project URL** and the **publishable** key into `CONFIG.supabaseUrl` and `CONFIG.supabaseAnonKey`. That key is meant to be public; the policy above only allows inserts. Never put the secret or service_role key in the page.
4. See sign-ups in Table editor → `waitlist`, or export as CSV.

The page sends `email`, `source` (hostname) and `referrer`. A duplicate email returns 409, which the page treats as success.

### Option B: Formspree (fastest, 50 sign-ups/month free)

1. Create a form at formspree.io, copy its id (the part after `/f/`).
2. Put it in `CONFIG.formspreeId`. Sign-ups arrive by email and in the Formspree dashboard.

## 2. Deploy (GitHub Pages on realize.company)

1. This repo's `main` branch is the site. The `CNAME` file names `realize.company`; `.nojekyll` tells Pages to serve the files as they are.
2. Repo Settings → Pages → Source: "Deploy from a branch", branch `main`, folder `/ (root)`. Custom domain: `realize.company`.
3. DNS at Porkbun (delete Porkbun's default parking records for `@` and `www` first; leave MX and other email records alone):

| Type | Host | Answer |
|---|---|---|
| A | (blank) | 185.199.108.153 |
| A | (blank) | 185.199.109.153 |
| A | (blank) | 185.199.110.153 |
| A | (blank) | 185.199.111.153 |
| CNAME | www | realize-tech.github.io |

4. When the Pages settings show the DNS check passed, tick "Enforce HTTPS".

## What's on the page

- The look follows the Realize pitch deck: near-black ground, off-white heavy condensed caps (Anton), one red (#d4432f), small monospace labels.
- A dim robot arm drawn on a canvas stands beside the wordmark and moves parts between two stacks. It holds still for visitors with "reduce motion" turned on.
- REALIZE wordmark, the line "Automating mechanical design.", one short sentence, the email form. No photos, customers, logos or numbers.
- One screen, no scrolling, on desktop and phones. The wordmark rises in on load; that is skipped for visitors with "reduce motion" turned on.
