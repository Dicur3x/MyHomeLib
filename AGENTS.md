# Working space

- Keep at least 8 GiB free on the Windows system drive before builds, archive processing, installation or other disk-intensive work; monitor it during long jobs. Stop such work when the reserve is exhausted. Check the destination and temporary volume as well.
- Place new build outputs, test profiles and large temporary data on G: (the existing HomeLibre work cache), not the system drive. Clean only positively identified files owned by this task.
- Remove task-owned scratch exports, copied runtimes and intermediate build files as soon as their verification finishes. Use automatically cleaned directories for isolated runs and retain only evidence and fixtures needed to reproduce results.
- Never use drive E: for tests, test inputs, outputs or temporary files. The user reports that this drive is unreliable. Use G: for test work instead.
- Do not delete or move temporary files belonging to another active chat, including the game project. Do not delete conversation history to recover space.
- User libraries are tested using isolated copies. Keep unrelated untracked work intact.

## App update compatibility

- Before publishing an app update, test the exact compact archive on x86 and x64 with the updater from each of the two preceding public releases. Begin with the older application's update check and download action while the applicable component updates are visible, and finish at the restarted catalogue. A test that pre-stages the standalone archive exercises only installation. If an older updater rejects the archive, keep the verified intermediate release downloadable and document that upgrade path in the new release notes.

## Reading and conversion component updates

- For every app or component release, compare the effective component feed and package hashes against the previous release on both architectures. Check both the current and legacy feed entries where they differ. Distinguish upstream library changes from HomeLibre adapter changes.
- For each changed reader, decoder, converter or shared dependency, review its format-specific rules and past fixes in the source, changelog and regression cases. Run the existing cases for all formats and output paths the change affects. Verify opening in the reader, conversion and reopening the result using the exact candidate packages. Check content and layout against the expected result, including applicable damaged-input behavior. Record any cases that could not be verified.
- Compare the previous and candidate modules on the same fixtures while holding the rest of the client fixed. Check changes in both directions, including text, illustrations, references and reading order. Verify intentional differences against the source rather than treating an equal count or a successful open as proof of fidelity.
- Publish reader and conversion modules independently when the package preserves the existing client contract. Check the exact module update on both architectures with the two preceding public clients, keeping the catalogue, reader and other modules at their original versions. Repeat the relevant fixed cases on those clients, including the content or layout assertions that originally identified the defects. Keep the last compatible package available if a new package requires a changed client.
- For DocSharp, verify the four pinned DOC/Common/PPT/XLS assemblies together with the matching HomeLibre helper. New bundles declare `reader_protocol` in `DOC_RUNTIME.json`. The package builder checks it against the helper's `--version` output and the updater checks it before replacing installed files. Include old Word formatting and drawings, slide and sheet order, text and illustration preservation, and the behavior for unsupported embedded objects. Verify a fresh installation and an upgrade from the prior component before publishing a changed bundle.
