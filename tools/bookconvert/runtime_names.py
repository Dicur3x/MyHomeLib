"""Find a bundled tool by its current name or its name in older modules."""

from pathlib import Path


def runtime_file(canonical: Path) -> Path:
    if canonical.is_file():
        return canonical
    legacy = canonical.with_name('HomeLib' + canonical.name[len('HomeLibre'):])
    return legacy if legacy.is_file() else canonical
