# Releases

Procedure: `docs/release/RELEASING.md`. Rules to remember:

- The **tag name is the version** and decides alpha, beta or release (the packager's rule: the word `alpha`, else
  `beta`, else release). `1.0.0-rc.1` is a release.
- **Gitea is the source of truth; GitHub is a push mirror.** Never push, merge, tag or edit a release on GitHub by
  hand. Pushing a tag publishes to real addon sites once projects exist, so it is always the maintainer's decision.
- A site receives files only when its project ID is in `ClickGrid.toc`.
- **WoWInterface has no beta channel**: betas are not uploaded there unless the variable `WOWI_UPLOAD_BETA` is `true`.
- **Secrets** (`CF_API_KEY`, `WOWI_API_TOKEN`, `WAGO_API_TOKEN`) live only in GitHub's Actions secrets. No file, log
  line, artifact or message ever contains a value.
- The package is made by the vendored BigWigs packager driven by `.pkgmeta`; `tools/package_release.py` reproduces it
  offline and `--parity` proves they agree.
- A tag must be on a commit that is on `master`; the version is not edited anywhere.
