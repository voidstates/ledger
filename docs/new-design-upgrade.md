# Moving to the new Ledger design

PR #4 replaced the old master implementation with the tested Bento implementation. The Neon Bento update restyles that implementation without changing its financial storage model. It removes the old UI, raster application artwork, Google Drive modules, and obsolete Android workflow from the new source tree. Git history remains available.

## Existing data

Bento version 1 workspace files continue to work, including LKR, category types, dated plans, planned-payment links, and bill categories. The current Bento data format uses one validated `<workspace>.json` file per workspace, with preferences in `settings.ini`.

Older master releases used a different Workspace/JavaScript finance implementation and `workspace.json` storage. This replacement does not implement an automatic converter for those legacy files. Do not assume an old master backup can be restored as a Bento backup. Keep an independent copy of the old app's data and backups before switching, and use an isolated `LEDGER_DATA_DIR` when reviewing legacy installations. Legacy files are not intentionally deleted by this PR.

Android uses package `com.voidstates.ledger.bento` and launcher name **Ledger Bento Preview**. Updates from prior Bento previews use the same signing key and preserve that package's private storage. Older non-Bento APK packages retain separate storage and are not migrated automatically.

The new Windows source target has no verified installer yet. Old Windows/Linux release binaries are not evidence that the new design has native Windows packaging.

## GitHub changes

The replacement is proposed in a pull request against master. The replacement was merged into master; the Neon Bento redesign is a follow-up pull request. The new README presents the current desktop/mobile screenshots, the current signed APK, current feature status, local QR pairing, and build instructions.

Older GitHub release objects and their binary assets are removed at the repository owner's request. The tested new-design Android release and its checksum remain available. Source history and tags are retained.

## Validation

The application source starts from the already tested Bento branch: 33 desktop cases and the Android emulator's offline UI, camera startup/cancellation, and real bidirectional TLS sync checks. This PR also enables APK validation on pull requests and master pushes. Pull request builds do not publish releases or receive APK signing secrets. The existing tested download remains available while the replacement is reviewed.
