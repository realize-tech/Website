# Realize teaser landing page

One static page: `index.html`, plus one 3D model, `assets/so101.glb`. No build step. Fonts load from Google Fonts and three.js from the jsDelivr CDN (pinned to 0.170.0); everything else is inline.

The live site stores sign-ups in the Supabase project `realize-website`, table `waitlist`.

To look at it locally, serve the folder (`python3 -m http.server`) and open `http://localhost:8000`. Opening the file directly shows the page without the arm, because browsers block module scripts and model loading from `file://`.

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

## 3. Welcome email (optional)

Each new sign-up can get one thank-you email. The design is `email/welcome.html` (open it in a browser to preview); its picture is `assets/email-arm.jpg`, loaded from the live site. Sending is done by a database trigger, `supabase/welcome_email.sql`, which calls [Resend](https://resend.com) (free up to 3,000 emails a month, 100 a day). Nothing is sent until all three steps are done:

1. Resend: create an account, add the domain `realize.company`, and add the DNS records it shows at Porkbun. Wait until Resend marks the domain verified, then create an API key with "Sending access".
2. Supabase, SQL editor: store the key with `select vault.create_secret('re_your_key_here', 'resend_api_key');`. Type it there, never into a file in this repo.
3. Supabase, SQL editor: paste and run all of `supabase/welcome_email.sql`.

The sender is `Realize <hello@realize.company>`; change it in the SQL file if you want another address. `realize.company` has no mailbox yet, so replies to that address go nowhere until you set one up. A duplicate sign-up creates no new row and so sends no second email. If Resend is down or the key is missing, the sign-up is still saved. To stop the emails: `drop trigger waitlist_welcome on public.waitlist;`.

## 4. Bounce tracking (optional)

A sign-up with a mistyped address is still saved, and its welcome email bounces a little later, so the page cannot tell the visitor. Two things deal with that:

- **On the page:** if the part after the `@` is one slip away from a common mail provider (`gmial.com`, `gmail.con`), the form asks "Did you mean …?" once. The visitor can take the correction or press join again to keep what they typed. The provider list is `KNOWN` in `index.html`.
- **In the database:** `supabase/bounces.sql` adds `delivered_at`, `bounced_at` and `bounce_reason` to the waitlist and a function, `public.resend_event`, that Resend calls as a webhook. It only accepts calls carrying Resend's signature.

Setup:

1. Supabase, SQL editor: paste and run all of `supabase/bounces.sql`.
2. Resend → Webhooks → Add webhook. Endpoint URL: `https://<project-ref>.supabase.co/rest/v1/rpc/resend_event?apikey=<publishable key>` (the same public key as in `index.html`). Events: `email.delivered`, `email.bounced`, `email.complained`.
3. Copy the webhook's signing secret (`whsec_…`) and store it in the Supabase SQL editor with `select vault.create_secret('whsec_your_secret_here', 'resend_webhook_secret');`. Never put it in this repo. Until it is stored, every call is refused.

Before writing to the list, leave out the dead addresses: `select email from public.waitlist where bounced_at is null order by created_at;`

## What's on the page

- A warm grey-white ground (`#ecebe8`) with a soft light spot behind the arm and a faint paper grain, warm near-black type, and one vermilion (`#e5472b`) that appears only on the fastener being chosen and its leader line.
- Type: Host Grotesk at regular weight for the wordmark and headline, Geist Mono for the small labels.
- The animation follows the product as shown in our demo: Realize reads the screws, nuts and standoffs out of a CAD assembly, picks a supplier part for each, and writes the parts back into the model. It does not source the printed parts or the servos.
- The arm stands for a customer's design, so it is a quiet see-through drawing (a real SO-101, rendered with three.js, like glass with inked edges, no lighting or shadow). It appears once and stays.
- The fasteners carry the story. They start as faint marks ("Reading CAD"). Then, one kind at a time, each lights up in vermilion and turns solid as its supplier part is chosen ("Choosing supplier parts"). When all are done the arm moves for a few seconds with the parts in place ("Written back into your CAD"), the list clears, and it repeats (about 28 seconds a loop).
- The parts list beside the arm has three columns: quantity, "In your CAD", "Supplier part". A row opens for each kind of fastener, counts its pieces, shows "Searching catalog", then resolves to a part number. A thin vermilion line joins the fastener being chosen to its row. On screens narrower than 1280 px the list sits above the form and shows the two newest rows, without the line; on short narrow screens it is hidden.
- The four rows and their quantities are taken from our own SO-101 run (the demo video). That run found six fastener types, 79 pieces; the page shows the four types with an orderable match (55 pieces) and leaves out the two tapping-screw types that only had stand-in catalogue rows. No supplier is named: the part numbers are made-up generic codes (`PHS-M3-06` and so on) with "In stock" under them. Where the marks sit on the arm is illustrative, not the real hole positions: the meshes we use contain no fasteners.
- Bottom left: "Automating mechanical design." and one sentence. Bottom right: the email form. No photos, customers, logos or numbers.
- One screen, no scrolling, on desktop and phones. For visitors with "reduce motion" turned on, the arm is shown finished and still.
- If WebGL, the CDN or the model is unavailable, the page shows everything except the arm; the form does not depend on it.

## The arm model

`assets/so101.glb` holds the 13 distinct meshes of the SO-101 follower arm from [TheRobotStudio/SO-ARM100](https://github.com/TheRobotStudio/SO-ARM100) (`Simulation/SO101`), which is licensed under Apache-2.0. See `assets/NOTICE.md`. The meshes were changed for the web: simplified from 322,564 to 80,938 triangles, quantised and meshopt-compressed (288 KB). The joint positions in `index.html` (`LINKS`, `JOINTS`) come from `so101_new_calib.urdf` in the same folder.

To change how it looks or moves, edit the constants near the top of the module script in `index.html`: `FAST` (the fastener rows: name, part number, quantity, drawn size, seconds spent on it), `SUPPLIER`, `POSE` (joint angles in radians), `READ`, `GAP`, `MOVE`, `OUT` (timing in seconds), `GLASS` and `EDGE` (how strongly the arm is drawn), and the colours `INK` and `HOT`.
