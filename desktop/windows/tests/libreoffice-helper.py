# Asks a running LibreOffice what it holds. The trial script starts LibreOffice listening on a local port and calls
# this file with LibreOffice's own Python, one question per call; every answer is one or more printed lines.
#
#   setup                    first-start tip window off (the only setting the trials change)
#   new writer|calc|impress  close what is open and open an empty document of that kind, ready for typing
#   put <code points>        the program itself puts this text where typed text would go (no keyboard involved)
#   read                     what is stored: text as code points, fonts, languages, direction, cursor places
#   fonts                    the fonts LibreOffice really draws the document with (read from its PDF export)
#   font <name>              give the whole text this font for right-to-left scripts, as a person would from the font box
#   fontorder <name> ...     where these fonts stand in LibreOffice's own list of installed fonts
#   replace <font> = <font>  add a pair to LibreOffice's font replacement table (Tools, Options, Fonts), always applied
#   quit                     close LibreOffice
import os
import re
import sys
import tempfile
import time

import uno
from com.sun.star.awt import Point, Size
from com.sun.star.beans import PropertyValue

PORT = int(os.environ.get('RLI_LIBREOFFICE_PORT', '2002'))
ZOOM = {'writer': 200, 'calc': 250, 'impress': 100}
KINDS = {
    'writer': ('com.sun.star.text.TextDocument', 'private:factory/swriter', 'writer_pdf_Export'),
    'calc': ('com.sun.star.sheet.SpreadsheetDocument', 'private:factory/scalc', 'calc_pdf_Export'),
    'impress': ('com.sun.star.presentation.PresentationDocument', 'private:factory/simpress', 'impress_pdf_Export'),
}


def prop(name, value):
    p = PropertyValue()
    p.Name = name
    p.Value = value
    return p


def connect():
    local = uno.getComponentContext()
    resolver = local.ServiceManager.createInstanceWithContext('com.sun.star.bridge.UnoUrlResolver', local)
    last = None
    for _ in range(90):
        try:
            return resolver.resolve('uno:socket,host=localhost,port=%d;urp;StarOffice.ComponentContext' % PORT)
        except Exception as e:  # LibreOffice is still starting
            last = e
            time.sleep(1)
    raise SystemExit('LibreOffice did not answer on port %d: %s' % (PORT, last))


def code_points(text):
    return ' '.join('%04X' % ord(c) for c in text)


def locale_name(loc):
    return '-'.join(x for x in (loc.Language, loc.Country, loc.Variant) if x) or 'none'


def documents(desktop):
    found = []
    it = desktop.Components.createEnumeration()
    while it.hasMoreElements():
        found.append(it.nextElement())
    return found


def current(desktop):
    for doc in documents(desktop):
        for kind, (service, _, _) in KINDS.items():
            if hasattr(doc, 'supportsService') and doc.supportsService(service):
                return kind, doc
    raise SystemExit('no document is open')


def setup(ctx):
    provider = ctx.ServiceManager.createInstanceWithContext('com.sun.star.configuration.ConfigurationProvider', ctx)
    node = provider.createInstanceWithArguments(
        'com.sun.star.configuration.ConfigurationUpdateAccess',
        (prop('nodepath', '/org.openoffice.Office.Common/Misc'),),
    )
    node.setPropertyValue('ShowTipOfTheDay', False)
    node.commitChanges()
    settings = ctx.ServiceManager.createInstanceWithContext('com.sun.star.configuration.ConfigurationProvider', ctx)
    product = settings.createInstanceWithArguments(
        'com.sun.star.configuration.ConfigurationAccess', (prop('nodepath', '/org.openoffice.Setup/Product'),)
    )
    print('LibreOffice %s' % product.getPropertyValue('ooSetupVersionAboutBox'))
    for path, name in (
        ('/org.openoffice.Office.Common/I18N/CTL', 'CTLFont'),
        ('/org.openoffice.Office.Linguistic/General', 'DefaultLocale_CTL'),
        ('/org.openoffice.Setup/L10N', 'ooLocale'),
    ):
        try:
            access = settings.createInstanceWithArguments(
                'com.sun.star.configuration.ConfigurationAccess', (prop('nodepath', path),)
            )
            print('setting %s %s = [%s]' % (path, name, access.getPropertyValue(name)))
        except Exception as e:
            print('setting %s %s not read: %s' % (path, name, e))


def new(desktop, kind):
    for doc in documents(desktop):
        try:
            doc.close(True)
        except Exception:
            pass
    doc = desktop.loadComponentFromURL(KINDS[kind][1], '_blank', 0, ())
    controller = doc.CurrentController
    if kind == 'writer':
        controller.ViewSettings.ZoomType = 3
        controller.ViewSettings.ZoomValue = ZOOM[kind]
    elif kind == 'calc':
        controller.ZoomType = 3
        controller.ZoomValue = ZOOM[kind]
        sheet = doc.Sheets.getByIndex(0)
        sheet.Columns.getByIndex(0).Width = 9000
        controller.select(sheet.getCellRangeByName('A1'))
    else:
        page = doc.DrawPages.getByIndex(0)
        while page.Count:
            page.remove(page.getByIndex(0))
        box = doc.createInstance('com.sun.star.drawing.TextShape')
        page.add(box)
        box.Position = Point(1500, 3000)
        box.Size = Size(24000, 6000)
        box.TextAutoGrowHeight = False
        box.TextAutoGrowWidth = False
        box.CharHeight = 60.0
        box.CharHeightComplex = 60.0
        controller.select(box)
    doc.CurrentController.Frame.ContainerWindow.setFocus()
    print('opened %s' % kind)


def put(desktop, text):
    kind, doc = current(desktop)
    if kind == 'writer':
        cursor = doc.CurrentController.ViewCursor
        doc.Text.insertString(cursor, text, False)
    elif kind == 'calc':
        doc.Sheets.getByIndex(0).getCellRangeByName('A1').String = text
    else:
        doc.DrawPages.getByIndex(0).getByIndex(0).String = text
    print('put %s' % code_points(text))


def runs_of(paragraph):
    """Stretches of one paragraph that share fonts and languages, as LibreOffice stores them."""
    out = []
    it = paragraph.createEnumeration()
    while it.hasMoreElements():
        part = it.nextElement()
        if not part.String:
            continue
        out.append(
            '[%s] western font %s, complex font %s, western language %s, complex language %s'
            % (
                code_points(part.String),
                part.CharFontName,
                part.CharFontNameComplex,
                locale_name(part.CharLocale),
                locale_name(part.CharLocaleComplex),
            )
        )
    return ' ; '.join(out)


def read(desktop):
    kind, doc = current(desktop)
    if kind == 'writer':
        view = doc.CurrentController.ViewCursor
        it = doc.Text.createEnumeration()
        number = 0
        while it.hasMoreElements():
            p = it.nextElement()
            number += 1
            view.gotoRange(p.Start, False)
            places = [view.Position.X]
            for _ in range(len(p.String)):
                if not view.goRight(1, False):
                    break
                places.append(view.Position.X)
            print('STORED %s' % code_points(p.String))
            print(
                'DETAIL paragraph %d | direction %s (0 left to right, 1 right to left, 4 follows the page) | '
                'alignment %s (0 left, 1 right) | %s | cursor place at each step %s'
                % (number, p.WritingMode, p.ParaAdjust, runs_of(p), places)
            )
    elif kind == 'calc':
        cell = doc.Sheets.getByIndex(0).getCellRangeByName('A1')
        print('STORED %s' % code_points(cell.String))
        below = doc.Sheets.getByIndex(0).getCellRangeByName('A2')
        if below.String:
            print('STORED %s' % code_points(below.String))
        parts = []
        it = cell.createEnumeration()
        while it.hasMoreElements():
            parts.append(runs_of(it.nextElement()))
        print(
            'DETAIL cell A1 | alignment %s | direction %s (4 follows the text) | cell complex font %s | %s'
            % (cell.HoriJustify.value, cell.WritingMode, cell.CharFontNameComplex, ' / '.join(parts))
        )
    else:
        box = doc.DrawPages.getByIndex(0).getByIndex(0)
        for line in box.String.split('\n'):
            print('STORED %s' % code_points(line))
        parts = []
        it = box.createEnumeration()
        while it.hasMoreElements():
            p = it.nextElement()
            parts.append('direction %s, alignment %s, %s' % (p.WritingMode, p.ParaAdjust, runs_of(p)))
        print('DETAIL text box | %s' % ' / '.join(parts))


def fonts(desktop):
    kind, doc = current(desktop)
    path = os.path.join(tempfile.gettempdir(), 'rli-libreoffice-fonts.pdf')
    doc.storeToURL(uno.systemPathToFileUrl(path), (prop('FilterName', KINDS[kind][2]),))
    with open(path, 'rb') as f:
        data = f.read()
    names = sorted(set(m.decode('latin-1').split('+')[-1] for m in re.findall(rb'/FontName\s*/([^\s/<>\[\]]+)', data)))
    print('DRAWN WITH %s' % (', '.join(names) or 'no font found in the export'))


def font(desktop, name):
    kind, doc = current(desktop)
    if kind == 'writer':
        cursor = doc.Text.createTextCursor()
        cursor.gotoStart(False)
        cursor.gotoEnd(True)
        cursor.CharFontNameComplex = name
    elif kind == 'calc':
        doc.Sheets.getByIndex(0).getCellRangeByName('A1').CharFontNameComplex = name
    else:
        doc.DrawPages.getByIndex(0).getByIndex(0).CharFontNameComplex = name
    print('font for right-to-left scripts set to %s' % name)


def fontorder(ctx, names):
    toolkit = ctx.ServiceManager.createInstanceWithContext('com.sun.star.awt.Toolkit', ctx)
    device = toolkit.createScreenCompatibleDevice(1, 1)
    seen = []
    for d in device.getFontDescriptors():
        if d.Name not in seen:
            seen.append(d.Name)
    for name in names:
        place = seen.index(name) + 1 if name in seen else 0
        print('FONT LIST %s: %s of %d' % (name, place if place else 'not in the list', len(seen)))


def replace(ctx, pair):
    old, new = [x.strip() for x in pair.split('=')]
    provider = ctx.ServiceManager.createInstanceWithContext('com.sun.star.configuration.ConfigurationProvider', ctx)
    node = provider.createInstanceWithArguments(
        'com.sun.star.configuration.ConfigurationUpdateAccess',
        (prop('nodepath', '/org.openoffice.Office.Common/Font/Substitution'),),
    )
    node.setPropertyValue('Replacement', True)
    pairs = node.getByName('FontPairs')
    entry = pairs.createInstance()
    entry.setPropertyValue('ReplaceFont', old)
    entry.setPropertyValue('SubstituteFont', new)
    entry.setPropertyValue('Always', True)
    entry.setPropertyValue('OnScreenOnly', False)
    name = '_%d' % len(pairs.getElementNames())
    pairs.insertByName(name, entry)
    node.commitChanges()
    print('replacement table: %s is replaced by %s, always' % (old, new))


def main():
    command = sys.argv[1]
    ctx = connect()
    desktop = ctx.ServiceManager.createInstanceWithContext('com.sun.star.frame.Desktop', ctx)
    if command == 'setup':
        setup(ctx)
    elif command == 'new':
        new(desktop, sys.argv[2])
    elif command == 'put':
        put(desktop, ''.join(chr(int(x, 16)) for x in ' '.join(sys.argv[2:]).split()))
    elif command == 'read':
        read(desktop)
    elif command == 'fonts':
        fonts(desktop)
    elif command == 'font':
        font(desktop, ' '.join(sys.argv[2:]))
    elif command == 'fontorder':
        fontorder(ctx, ' '.join(sys.argv[2:]).split(','))
    elif command == 'replace':
        replace(ctx, ' '.join(sys.argv[2:]))
    elif command == 'quit':
        try:
            desktop.terminate()
        except Exception:
            pass
    else:
        raise SystemExit('unknown question: %s' % command)


if __name__ == '__main__':
    main()
