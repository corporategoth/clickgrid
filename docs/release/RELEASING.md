# Releasing ClickGrid

The version is the **tag name**; nothing in the repository is edited to bump it (`## Version: @project-version@`).

## Tag names

| Tag | Type | CurseForge | Wago | WoWInterface | Forge releases |
| --- | --- | --- | --- | --- | --- |
| `1.0.0` | release | release | stable | uploaded | full release |
| `1.0.0-beta.1` | beta | beta | beta | not uploaded | prerelease |
| `1.0.0-alpha.1` | alpha | alpha | alpha | not uploaded | prerelease |

The word `alpha` anywhere in a tag makes an alpha, else `beta` makes a beta, else it is a **release**. So `1.0.0-rc.1`
reaches every stable user. A tag must start with a digit (optionally after `v`).

## One-time setup

1. **GitHub mirror.** Gitea is the source of truth. A push mirror on the Gitea repository sends commits and tags to
   the GitHub repository, and a Gitea `release` webhook to the release-sync service keeps release pages in step, as
   for Rotation Master. Check that the token each of them uses may write the new GitHub repository.
2. **Addon sites.** Create a project on each site, then put its ID in `ClickGrid.toc`:
   `## X-Curse-Project-ID:`, `## X-Wago-ID:`, `## X-WoWI-ID:`. A site is used only once its ID is there.
3. **GitHub secrets** (Settings > Secrets and variables > Actions): `CF_API_KEY`, `WAGO_API_TOKEN`,
   `WOWI_API_TOKEN`. A site with an ID but no secret stops the release before anything is uploaded.
4. Optional GitHub variables: `WOWI_UPLOAD_BETA=true`, `BETA_GUIDE_URL`.

Gitea needs only its built-in release token, or `RELEASE_TOKEN` if that token cannot write releases.
GitHub Actions is the only publisher to the addon sites.

## Before tagging

1. Merge everything into `master` (merge commit or fast-forward, no squash).
2. The Tests workflow is green on that commit.
3. Write `docs/release/notes/<tag>.md`: highlights, fixes, known issues, upgrade notes. A stable tag requires it;
   a beta falls back to a summary of commit subjects.
4. Dry run from a clean checkout:

   ```sh
   python3 tools/check
   python3 tools/release_notes.py --tag 1.0.0 --target gitea
   python3 tools/package_release.py --tag 1.0.0 --check
   python3 tools/package_release.py --parity
   python3 tools/release_plan.py --tag 1.0.0 --dry-run
   ```
5. Install the zip into a clean `Interface/AddOns` in the game and try it, with and without Clicked.

## Tagging

```sh
git tag -a 1.0.0 -m "ClickGrid 1.0.0" <commit-on-master>
git push origin 1.0.0
```

Push tags to Gitea only. Confirm the GitHub mirror has the commit first: the GitHub publisher refuses a tag that is
not reachable from its `master`. Never move or delete a published tag; release the next number.

## After the run

Both release runs are green; each forge has the release with its zip; each addon site that has a project shows the
file with the right type and game version. A manual GitHub run with `dry_run` on rehearses without uploading; with
it off it publishes, so do not rerun a successful publication.

## Backing out

Remove or archive a bad file by hand on each site, then fix forward with a new tag.
