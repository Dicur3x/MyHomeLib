# Working space

- Keep at least 8 GiB free on the Windows system drive before builds, archive processing, installation or other disk-intensive work; monitor it during long jobs. Stop such work when the reserve is exhausted. Check the destination and temporary volume as well.
- Place new build outputs, test profiles and large temporary data on G: (the existing HomeLibre work cache), not the system drive. Clean only positively identified files owned by this task.
- Remove task-owned scratch exports, copied runtimes and intermediate build files as soon as their verification finishes. Use automatically cleaned directories for isolated runs and retain only evidence and fixtures needed to reproduce results.
- Never use drive E: for tests, test inputs, outputs or temporary files. The user reports that this drive is unreliable. Use G: for test work instead.
- Do not delete or move temporary files belonging to another active chat, including the game project. Do not delete conversation history to recover space.
- User libraries are tested using isolated copies. Keep unrelated untracked work intact.

## App update compatibility

- Before publishing an app update, test the exact compact archive on x86 and x64 with the updater from each of the two preceding public releases. If an older updater rejects the archive, keep the verified intermediate release downloadable and document that upgrade path in the new release notes.
