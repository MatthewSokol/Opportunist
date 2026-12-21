# CurseForge audit

Every change made to this project's CurseForge pages through the browser: the plan, the backup, the approvals, what was done and the review. Append only; entries are kept at least 2 weeks (wow-mod-seo `references/curseforge-ui.md` §5).

## 2026-12-20: GitHub social link and source (plan section 16)

- **Plan:** CurseForge update plan page, section 16 "GitHub links" (project 1860189): General → Social Links → Add Socials → Github: https://github.com/MatthewSokol/Opportunist; Source → Source Code: GitHub, https://github.com/MatthewSokol/Opportunist; Automatic Packaging stays "No automatic packaging". The repo was private; it was made public 2026-12-20 on the user's go-ahead in chat ("Yes, make public"), after a privacy scan of its files, full history, issues, PRs and every committed image (Windows OCR) found no real names, emails, paths or secrets.
- **Approved:** all 15 rows of section 16 ticked and "Proceed with UI driven update" clicked 2026-12-20 17:58 UTC (ticked content matched each row's hash).
- **Backup:** `docs/curseforge-backup/2026-12-20/links.json`: social links and source settings as read at 17:58 UTC, before the change (no social links; source not public).
- **Done (2026-12-20, finished by 18:07 UTC):** sign-in checked first; social link added and General saved ("Changes saved successfully"); source set to GitHub with the repo URL and saved. Read back: social link GitHub (type 13) https://github.com/MatthewSokol/Opportunist; source host GitHub, https://github.com/MatthewSokol/Opportunist, no automatic packaging.
- **Not done:** nothing.
- **Validation:** pending: the validation page, checked in incognito.

## 2026-12-20: Base slug (opportunist-crafter-alerts → opportunist)

- **Why:** CurseForge keeps the slug made from the name at creation; the subtitle stuck in the address (wow-mod-seo 0.10.0, base slug rule).
- **Plan:** approval page "Opportunist CurseForge slug", row 1.1: General → Slug `opportunist-crafter-alerts` → `opportunist`, nothing else. Row 1.2 (no tick): no repo, skill or note links the old address; the TOC links `curseforge.com/projects/1860189`.
- **Checks:** signed in, project 1860189 opens on General (23:30 UTC); `opportunist` is free (site 404, cfwidget 404).
- **Backup:** `docs/curseforge-backup/2026-12-20/general-slug.json` (name, slug, summary, 23:31 UTC).
- **Approved:** row 1.1 ticked (hash b6472162, matching the row) and "Proceed with UI driven update" clicked 2026-12-21 20:24 UTC; the user also said "Done, go ahead" in chat.
- **Done (2026-12-21):** access rechecked (signed in, General showed the backed-up values); Slug field set to `opportunist`, nothing else; Save gave "Changes saved successfully". Read back after reload: the Project Page link is https://www.curseforge.com/wow/addons/opportunist; cfwidget lists the same URL.
- **Old address:** https://www.curseforge.com/wow/addons/opportunist-crafter-alerts still serves the project's page (no redirect, no 404), so old links keep working.
- **Not done:** nothing. Links: none to update (row 1.2).
- **Validation:** pending: the validation page, checked in incognito.
