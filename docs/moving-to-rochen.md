# Moving WorkHub from Netlify to Rochen

## What has to move (and what doesn't)

WorkHub is a plain website: the files in `public/` and nothing else. Everything that "runs"
lives in Supabase and stays exactly where it is:

| Piece | Where it runs | Affected by the move? |
|---|---|---|
| Screens and math (`public/index.html`, `hub.js`, `config.js`, icons) | The web host | **Yes**, these files get copied to Rochen |
| Jobs, bills, estimates, team list, sign-in | Supabase | No |
| Reading bill PDFs and writing insights (`claude` function) | Supabase Edge Functions | No |
| Admin password resets (`team-admin` function) | Supabase Edge Functions | No |
| Emailed vendor invoices (`invoice-inbox` + Google script) | Supabase + Google Apps Script | No |

The audit found **no Netlify Functions, no scheduled functions, no redirects and no Netlify
environment variables**. The only Netlify-specific file is `netlify.toml`, which sets the
publish folder and a few security / "always load the newest version" headers. Those headers
are reproduced for Rochen's Apache server in `deploy/rochen/.htaccess`.

Because the address stays `workhub.advancedaluminum.com`, nothing in Supabase needs to change
(Site URL, redirect URLs and the functions' `ALLOWED_ORIGIN` all stay the same).

## How the files get to Rochen

`.github/workflows/deploy-rochen.yml` copies `public/` plus the `.htaccess` to Rochen over
encrypted FTP (FTPS) on every merge to `main`, the same way Netlify publishes today, and
can also be run by hand from GitHub's **Actions** tab. Before the DNS switch nobody sees the
Rochen copy, so this just keeps it in step with Netlify. Setting the repository variable
`ROCHEN_AUTO_DEPLOY` to `false` pauses it.

## Steps

### 1. On Rochen (Mark, in cPanel)
1. **Domains** (or **Subdomains**): create `workhub.advancedaluminum.com`. Note its document
   root folder (cPanel usually suggests `workhub.advancedaluminum.com/` or `public_html/workhub/`).
2. **FTP Accounts**: create an FTP account (for example `deploy@advancedaluminum.com`) whose
   directory is that document root, with a long random password from a password manager.
3. Note the FTP server name shown under **Configure FTP Client**.

### 2. On GitHub (Mark)
Repository **Settings → Secrets and variables → Actions**:
- Secrets: `ROCHEN_FTP_SERVER`, `ROCHEN_FTP_USERNAME`, `ROCHEN_FTP_PASSWORD`
- Variable: `ROCHEN_SERVER_DIR` = `./` (when the FTP account's directory is the site folder)

Never paste the password into a chat or an email.

### 3. First upload and test (before anyone notices)
1. Merging this change runs the first upload (or **Actions → Deploy to Rochen → Run workflow**).
   It should finish green in about a minute.
2. Check the files arrived in cPanel **File Manager**.
3. Optional preview before DNS moves: on one computer, point `workhub.advancedaluminum.com`
   at the Rochen server's IP in the hosts file and open the site. Password sign-in, the
   dashboard and reading a bill should all work, because the address is unchanged.

### 4. Lower the DNS wait time (a day ahead)
advancedaluminum.com's DNS is at **Namecheap**. In Namecheap: **Domain List →
advancedaluminum.com → Manage → Advanced DNS**. Find the `workhub` CNAME record (it points
at the Netlify address) and write down its exact value; that is the rollback. Change only its
**TTL** to **5 min** and save.

### 5. Switch over (pick a quiet time, for example an evening)
1. In Namecheap **Advanced DNS**, delete the `workhub` CNAME and add an **A Record**:
   Host `workhub`, Value = the Rochen server IP, TTL 5 min. The main site already lives on
   Rochen, so the IP is the one on the `@` A record on the same page (cPanel also shows it
   as **Shared IP Address** on the home page). Leave every other record alone.
2. In cPanel **SSL/TLS Status**, run **AutoSSL** for `workhub.advancedaluminum.com` once
   the record points at Rochen. Until the certificate is issued (minutes, sometimes an hour)
   browsers may warn, which is why this is done in a quiet time.
3. Open the site, sign in, and check the dashboard, a job and a bill read.

### 6. Rollback (if anything is wrong)
In Namecheap, delete the `workhub` A record and re-add the `workhub` CNAME with the
Netlify value you wrote down in step 4. With the 5-minute TTL, people are
back on Netlify within minutes. No data is involved, since jobs live in Supabase.
For this to work, **leave the Netlify site and its custom domain in place** until Rochen has
run cleanly for about two weeks.

### 7. Retire Netlify (after two good weeks)
1. In Netlify, stop builds (**Site configuration → Build & deploy → Stop builds**), then
   remove the custom domain and delete the site.
2. Remove `netlify.toml` from the repository and update the README's hosting notes.
3. In Namecheap, set the `workhub` record's TTL back to Automatic.
