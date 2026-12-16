# SB2 Advisors website redesign

A redesign of the SB2 Advisors website (formerly sb2consultants.com, now sb2advisors.com), built as a plain static site: HTML, one stylesheet and one small script. There is no build step, framework or jQuery.

- Preview (once GitHub Pages is on): https://mlopezcorstar.github.io/sb2tuneup/
- Content source: the static copy in [sb2advisors-site](https://github.com/mlopezCorstar/sb2advisors-site)

## What's in it

| Path | Contents |
| --- | --- |
| `index.html` | Home page |
| `about-us-2/` | About Us (team bios) |
| `about-us/` + 3 sub-pages | Services |
| `category/insights/` (+ `page/2/`, `page/3/`) | Insights archive |
| 22 article folders, 4 case pages, `contact-us/`, `our-insights/`, `sample-page/`, `category/uncategorized/` | Same addresses as the original WordPress site |
| `404.html` | "Page not found" page |
| `assets/css/site.css` | All styles (mobile-first) |
| `assets/js/site.js` | Phone menu toggle (about 1 KB, no dependencies) |
| `assets/fonts/` | Self-hosted Inter and Source Serif 4 (SIL Open Font License) |
| `wp-content/uploads/` | Original photos and images, at their original paths, plus the renamed SB2 Advisors logo (`sb2logonew.png`) |
| `tools/` | The scripts used to generate and check this site (not needed to run it) |

All 39 pages keep their original addresses (`slug/index.html`), so existing links keep working. Every link is relative, so the site works both in the `/sb2tuneup/` subfolder on GitHub Pages and at the root of a custom domain.

## Deploy

### GitHub Pages (preview)

1. In this repository, open **Settings > Pages**.
2. Under **Build and deployment**, set **Source** to *Deploy from a branch*, **Branch** to `main`, folder `/ (root)`, then **Save**.
3. After a minute or two the site is live at https://mlopezcorstar.github.io/sb2tuneup/.

### Custom domain (sb2advisors.com), once the domain is bought

1. In **Settings > Pages > Custom domain**, enter `sb2advisors.com` and save. GitHub adds a `CNAME` file to the repository.
2. At the domain registrar, add these DNS records:
   - `A` records for `@`: `185.199.108.153`, `185.199.109.153`, `185.199.110.153`, `185.199.111.153`
   - `AAAA` records for `@` (optional, IPv6): `2606:50c0:8000::153`, `2606:50c0:8001::153`, `2606:50c0:8002::153`, `2606:50c0:8003::153`
   - `CNAME` record for `www`: `mlopezcorstar.github.io`
3. When the DNS check passes, tick **Enforce HTTPS**.

### Any other static host

Upload the contents of this folder to the web root. No server-side code is needed. Set the host's "not found" page to `404.html` if it supports one.

## Local preview

Serve the folder with any static file server and open the printed address, for example:

```
python -m http.server 8000
```

Opening the HTML files directly from disk also works, but folder links open as directory listings there, so a server is better.

## Editing content

Each page is a self-contained HTML file. Edit the text inside `<main>`; the header, footer and sidebar are repeated on every page, so change them everywhere (a find-and-replace across the folder) if you edit one.

To rebuild every page from the WordPress copy instead, run `perl tools/gen.pl <wordpress copy> <output folder> <folder with assets/ and wp-content/uploads/sb2logonew.png>`, then `perl tools/check.pl <wordpress copy> <output folder>` to check links and wording (the check accepts the old firm name in the WordPress copy as SB2 Advisors).

## Newsletter

The sign-up forms post to the existing Mailchimp list:
`https://sb2consultants.us8.list-manage.com/subscribe/post?u=cfc43b1af1ef02b5ad98466dd&id=d6e2ff204d`
(fields `NAME` and `EMAIL`, plus Mailchimp's standard hidden anti-spam field). The form opens Mailchimp's confirmation page in a new tab.

## Changes from the original site

- New layout, typography, colours, header, footer and components; the maroon brand colour `#900028` anchors the palette.
- The image slider on the home page is now a static grid of four case highlights; the service teasers and InSights teasers are cards.
- Removed WordPress and theme leftovers: jQuery and plugins, the Thesis CSS, emoji scripts, speculation rules and inline styles.
- Accessibility: semantic landmarks, skip link, keyboard-friendly phone menu, visible focus styles, labelled form fields, alt text on team photos and logos, WCAG AA text contrast, data tables with header rows.
- Wording is unchanged. Small fixes in the markup only:
  - Services page: the in-page links for Strategic Cost Reduction, Secretarial Re-Alignment and Objective Manager pointed to the wrong sections; they now go to the right ones.
  - Services page: a stray broken character (`�`) was removed.
  - Team photos now sit at the top of each bio instead of mid-paragraph.
  - Lists that WordPress had split into one list per item are joined back together.
  - The WordPress default "Sample Page" kept its text, but its link to a local WordPress dashboard (which never worked) is now plain text, and the page is marked `noindex`.
  - The empty "Our InSights" page now has a button to the Insights archive.
- The firm name is now SB2 Advisors everywhere it appears: page titles, descriptions, header, footer, logo (same file name and size, with the word "Advisors" in the original logo font) and article text. Generic uses of the word ("our consultants", "outside consultants", "Certified Management Consultant (CMC)") are unchanged. Email addresses now use @sb2advisors.com (mail to the domain is handled by IONOS). The Mailchimp form address (`sb2consultants.us8.list-manage.com`) keeps its old name because it is the Mailchimp account's own address, not the website's.
- Section labels on the home page ("How we help law firms", "Selected engagements" and similar) and button labels are new interface text.
