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

## What's on the page

- A warm grey-white ground (`#ecebe8`) with a soft light spot behind the arm and a faint paper grain, warm near-black type, and one vermilion (`#e5472b`) that appears only on a part while it is in flight.
- Type: Host Grotesk at regular weight for the wordmark and headline, Geist Mono for the small labels.
- The arm stands for a customer's design, not for our product, so it is drawn see-through, like glass with inked edges, with no lighting or shadow. It is a real SO-101, rendered with three.js. It starts as faint outlines. Its 17 parts then arrive one at a time, in vermilion until they settle, the finished arm moves for a few seconds, and it fades back to outlines and starts again (about 26 seconds a loop). The label at the top right counts the parts and ends on "Every part sourced".
- The parts list shows what the product does. It has two columns, "In your CAD" and "To order", and gains a row each time a new kind of part lands on the arm; a thin vermilion line joins the part in flight to its row. The six servos resolve to the exact catalogue part the SO-101 follower uses (Feetech STS3215, 7.4 V, 1/345 gear, from the upstream bill of materials) and count up to ×6; the eleven printed parts resolve to "3D print". On screens narrower than 1280 px the list sits above the form and shows only the three newest rows, without the line; on short narrow screens it is hidden.
- Bottom left: "Automating mechanical design." and one sentence. Bottom right: the email form. No photos, customers, logos or numbers.
- One screen, no scrolling, on desktop and phones. For visitors with "reduce motion" turned on, the arm is shown finished and still.
- If WebGL, the CDN or the model is unavailable, the page shows everything except the arm; the form does not depend on it.

## The arm model

`assets/so101.glb` holds the 13 distinct meshes of the SO-101 follower arm from [TheRobotStudio/SO-ARM100](https://github.com/TheRobotStudio/SO-ARM100) (`Simulation/SO101`), which is licensed under Apache-2.0. See `assets/NOTICE.md`. The meshes were changed for the web: simplified from 322,564 to 80,938 triangles, quantised and meshopt-compressed (288 KB). The joint positions in `index.html` (`LINKS`, `JOINTS`) come from `so101_new_calib.urdf` in the same folder.

To change how the arm looks or moves, edit the constants near the top of the module script in `index.html`: `POSE` (joint angles in radians while it is built), `T0`, `STEP`, `FLY`, `MOVE`, `OUT` (timing in seconds), `GLASS`, `EDGE0`, `EDGE1` (how strongly the arm is drawn), the colours `INK` and `HOT`, and `NAMES`, `BUY`, `MAKE` (the text of the parts list).
