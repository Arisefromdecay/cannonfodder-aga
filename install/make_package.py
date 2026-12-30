#!/usr/bin/env python3
"""Builds the install drawer "CannonFodderAGA Install" (no game data):

  python3 make_package.py <WHDLoad install template dir> <dir with CannonFodderAGA.Slave
                          and FodderAGA> <output dir>

Icons come from the WHDLoad 'Install Template' ("Xxx Install.info", Install.info,
ReadMe.info); APPNAME in Install.info is set to CannonFodderAGA. The game icon
CannonFodderAGA.info (OS3.5 colour icon) lies next to this script."""
import os, shutil, struct, sys

HERE = os.path.dirname(os.path.abspath(__file__))
APPNAME = 'CannonFodderAGA'


def set_tooltype(info, old_prefix, new):
    """replace the tooltype starting with old_prefix (each tooltype in a .info
    is a 32-bit length incl. the NUL, then the string)"""
    i = info.find(old_prefix.encode())
    if i < 4:
        sys.exit('tooltype %s not found' % old_prefix)
    n = struct.unpack('>I', info[i - 4:i])[0]
    s = new.encode('latin-1') + b'\0'
    return info[:i - 4] + struct.pack('>I', len(s)) + s + info[i + n:]


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    tpl, binaries, out = sys.argv[1:]
    xxx = os.path.join(tpl, 'Xxx Install')
    dst = os.path.join(out, APPNAME + ' Install')
    if os.path.exists(dst):
        shutil.rmtree(dst)
    os.makedirs(dst)
    shutil.copyfile(os.path.join(tpl, 'Xxx Install.info'), os.path.join(out, APPNAME + ' Install.info'))
    info = open(os.path.join(xxx, 'Install.info'), 'rb').read()
    open(os.path.join(dst, 'Install.info'), 'wb').write(set_tooltype(info, 'APPNAME=', 'APPNAME=' + APPNAME))
    shutil.copyfile(os.path.join(xxx, 'ReadMe.info'), os.path.join(dst, 'ReadMe.info'))
    for name in ('Install', 'ReadMe'):         # Amiga: LF, Latin-1
        t = open(os.path.join(HERE, name), encoding='utf-8').read().replace('\r\n', '\n')
        open(os.path.join(dst, name), 'wb').write(t.encode('latin-1'))
    shutil.copyfile(os.path.join(HERE, APPNAME + '.info'), os.path.join(dst, APPNAME + '.info'))
    for name in (APPNAME + '.Slave', 'FodderAGA'):
        shutil.copyfile(os.path.join(binaries, name), os.path.join(dst, name))
    print('written:', dst)
    for f in sorted(os.listdir(dst)):
        print('  %-24s %7d' % (f, os.path.getsize(os.path.join(dst, f))))


if __name__ == '__main__':
    main()
