---
title: Tag a hand-published first release on a commit that changed that package
author: Cocode
date: 2026-12-16
branch: goccd/tilapia
cost: { minutes: 1, tokens: 4729 }
id: l-22cc2d71
scope: repo
status: active
src: agent
touches:
  - release-please-config.json
  - ".release-please-manifest.json"
  - RELEASING.md
  - ".github/workflows/release.yml"
---

## Decided
After publishing a package to pub.dev by hand, create its `<package>-vX.Y.Z` tag on the newest commit on main's first-parent line that changed that package's folder (`git log --first-parent -1 origin/main -- packages/<package>`), so the release bot counts the version as released. The folder content there matches the upload, even when the upload ran from a later main.

## Tried and ruled out
Tagging the commit the upload ran from (the head of main, which had only changed another package) did not work. The release bot found the tag but still proposed a new minor version for the already published work, because it treats every commit of a package as new when the tagged commit is not among that package's own commits (release-please 17.6.0, `commitsAfterSha`).

## Watch out
- When the package arrived through a merge commit, tag the merge commit. Plain `git log -- packages/<package>` hides it and shows the branch commit; the release bot still counts the merge commit (it reads the conventional title in its body), so a tag on the branch commit would leave it looking unreleased.
- With no tag at all, the open release pull request also proposes the next version for the same changes.
- The bot recalculates only on a push to main. Re-run the last Release workflow run to refresh the open release pull request at once.
- Pushing the tag starts the publish workflow, which fails with "version already exists". This is expected and changes nothing on pub.dev.

In the code: `tool/pub_release.py <package> --publish` is the hand publish; `.github/workflows/release.yml` and `publish.yaml` are the two workflows; `gh run rerun <release run id>` refreshes the release pull request.
