import sys

import gi

gi.require_version('Gtk', '3.0')
from gi.repository import GLib, Gtk  # noqa: E402 (after require_version)

w = Gtk.Window(title='RLITEST')
e = Gtk.Entry()
w.add(e)
w.show_all()
e.grab_focus()


def dump():
    open(sys.argv[1], 'w', encoding='utf-8').write(e.get_text())
    return True


GLib.timeout_add(200, dump)
w.connect('destroy', Gtk.main_quit)
Gtk.main()
