# Working space

- Keep at least 8 GiB free on the Windows system drive before builds, archive processing, installation or other disk-intensive work; monitor it during long jobs. Stop such work when the reserve is exhausted. Check the destination and temporary volume as well.
- Place new build outputs, test profiles and large temporary data on G: (the existing HomeLibre work cache), not the system drive. Clean only positively identified files owned by this task.
- Remove task-owned scratch exports, copied runtimes and intermediate build files as soon as their verification finishes. Use automatically cleaned directories for isolated runs and retain only evidence and fixtures needed to reproduce results.
- Never use drive E: for tests, test inputs, outputs or temporary files. The user reports that this drive is unreliable. Use G: for test work instead.
- Do not delete or move temporary files belonging to another active chat, including the game project. Do not delete conversation history to recover space.
- User libraries are tested using isolated copies. Keep unrelated untracked work intact.

## App update compatibility

- Before publishing an app update, test the exact compact archive on x86 and x64 with the updater from each of the two preceding public releases. If an older updater rejects the archive, keep the verified intermediate release downloadable and document that upgrade path in the new release notes.

## Reading and conversion component updates

- For every app or component release, compare the effective component feed and package hashes against the previous release on both architectures. Check both the current and legacy feed entries where they differ. Distinguish upstream library changes from HomeLibre adapter changes.
- For each changed reader, decoder, converter or shared dependency, review its format-specific rules and past fixes in the source, changelog and regression cases. Run the existing cases for all formats and output paths the change affects. Verify opening in the reader, conversion and reopening the result using the exact candidate packages. Check content and layout against the expected result, including applicable damaged-input behavior. Record any cases that could not be verified.
- For DocSharp, verify the four pinned DOC/Common/PPT/XLS assemblies together with the matching HomeLibre helper. Include old Word formatting and drawings, slide and sheet order, text and illustration preservation, and the behavior for unsupported embedded objects. Verify a fresh installation and an upgrade from the prior component before publishing a changed bundle.
