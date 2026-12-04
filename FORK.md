# The 1SE fork of TUSKit

This fork carries changes the 1 Second Everyday iOS app ships before they're merged into
[tus/TUSKit](https://github.com/tus/TUSKit). It stays a GitHub fork of tus/TUSKit so that our
upstream pull requests can come from its branches.

## Branches

- **`1se`** is the default branch and holds everything we ship. Every release tag is cut from it.
- **`main`** mirrors tus/TUSKit's `main`. Never commit to it directly; it only fast-forwards to
  upstream.
- **Upstream PR branches** come off `main` and are the heads of our pull requests to tus/TUSKit.
  Keep each one until its pull request is merged or closed. Today those are
  `fix/patch-failed-request` (tus/TUSKit#233), `fix/background-session-deinit` (tus/TUSKit#234)
  and `fix/finish-reattached-uploads` (tus/TUSKit#235).

`git log main..1se` lists what we ship that upstream doesn't have.

```mermaid
gitGraph
    commit id: "tus/main"
    branch 1se
    commit id: "our fixes"
    commit id: "3.8.0-1se.11" tag: "3.8.0-1se.11"
    branch feature/next-thing
    commit id: "next change"
    checkout 1se
    merge feature/next-thing tag: "3.8.0-1se.12"
    checkout main
    branch fix/for-upstream
    commit id: "cherry-picked fix"
```

## Making a change

1. Branch off `1se` and open the pull request against `1se` in 1SecondEveryday/TUSKit. GitHub and
   `gh pr create` default a fork's pull requests to the parent repository, so run
   `gh repo set-default 1SecondEveryday/TUSKit` once in your clone and check the base before
   opening.
2. Keep one commit per logical change, with a conventional message (`fix(client): …`,
   `feat(api): …`), so each change can be cherry-picked upstream on its own later.

## Releasing

1. Tag the merged commit on `1se` with the next `3.8.0-1se.N` and push the tag. Never move or reuse
   a tag: Package.resolved pins the commit.
2. In OneSE, bump the `exact:` requirement in `OSESharedMovies/Package.swift` and resolve packages
   so `Package.resolved` picks up the new revision. The tags are semver pre-releases, which SwiftPM
   only matches with an exact requirement.

## Taking upstream changes

1. Fast-forward `main` to tus/TUSKit's `main`.
2. Merge `main` into `1se` in a pull request. Merging rather than rebasing keeps every released tag
   on `1se`'s history.

## Sending a change upstream

Branch off `main`, cherry-pick the commits from `1se`, and open the pull request against
tus/TUSKit. Once upstream merges it, the next merge of `main` into `1se` brings it back in.
