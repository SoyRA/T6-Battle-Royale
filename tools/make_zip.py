"""Makes a zip (or .iwd, which is a zip) from folders, with forward slashes in the paths.

Usage: python -I make_zip.py <out.zip> <folder_or_file>=<path in the zip> [...]
An empty path in the zip means its root.
"""
import os
import sys
import zipfile


def main():
    out, sources = sys.argv[1], sys.argv[2:]
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    names = set()
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for source in sources:
            path, _, inside = source.rpartition("=")
            if os.path.isfile(path):
                files = [(path, inside or os.path.basename(path))]
            elif os.path.isdir(path):
                files = [(os.path.join(d, f), os.path.join(inside, os.path.relpath(os.path.join(d, f), path)))
                         for d, _, fs in os.walk(path) for f in sorted(fs)]
            else:
                sys.exit("make_zip: not found: " + path)
            for real, name in files:
                name = name.replace(os.sep, "/")
                if name in names:
                    sys.exit("make_zip: twice in the zip: " + name)
                names.add(name)
                z.write(real, name)
    print("%s: %d files, %d bytes" % (os.path.basename(out), len(names), os.path.getsize(out)))


main()
