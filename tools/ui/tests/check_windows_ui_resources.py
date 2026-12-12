"""Verify that a fresh Delphi process can register both VCL control atoms."""
import ctypes
import sys
import uuid


def check(kernel):
    allocated = []
    try:
        for purpose in ("window", "control"):
            atom = kernel.GlobalAddAtomW(f"HomeLibre-test-{purpose}-{uuid.uuid4().hex}")
            if not atom:
                raise ctypes.WinError(ctypes.get_last_error())
            allocated.append(atom)
    finally:
        for atom in allocated:
            kernel.GlobalDeleteAtom(atom)


if __name__ == "__main__":
    try:
        check(ctypes.WinDLL("kernel32", use_last_error=True))
    except OSError as error:
        sys.exit(f"Windows global atom allocation failed ({error}). "
                 "Delphi controls may not receive events. Retry in a fresh Windows session.")
    print("PASS Windows global atoms for Delphi controls")
