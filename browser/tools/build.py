#!/usr/bin/env python3
"""Builds every browser package of RLI Rohingya Phonetic into dist/ (run tools/gen.py first).
Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute."""

import json
import os
import shutil
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VERSION = '1.3.5'
NAME = 'RLI Rohingya Phonetic Keyboard'
DESC = 'Rohingya Keyboard by RLI. A phonetic layout based on the US key positions.'
DIST = os.path.join(ROOT, 'dist')
shutil.rmtree(DIST, ignore_errors=True)
ICONS = {s: f'icons/{s}.png' for s in ('16', '32', '48', '128')}


def base():
    return {
        'manifest_version': 3,
        'name': NAME,
        'short_name': 'RLI Rohingya Phonetic',
        'version': VERSION,
        'description': DESC,
        'author': 'Shofi Alom',
        'icons': ICONS,
        'permissions': ['storage', 'scripting'],
        'host_permissions': ['<all_urls>'],
        'action': {'default_title': 'RLI Rohingya Phonetic', 'default_popup': 'popup.html', 'default_icon': ICONS},
        'commands': {
            'toggle-rli': {
                'suggested_key': {'default': 'Alt+Shift+K', 'mac': 'MacCtrl+Shift+K'},
                'description': 'Turn RLI Rohingya Phonetic on or off',
            }
        },
        'content_scripts': [
            {
                'matches': ['<all_urls>'],
                'js': ['rli-data.js', 'rli-engine.js', 'rli-suggest.js', 'content.js'],
                'all_frames': True,
                'match_about_blank': True,
                'run_at': 'document_start',
            }
        ],
    }


def copy_common(d):
    os.makedirs(os.path.join(d, 'icons'))
    for s in ('16', '32', '48', '128'):
        shutil.copy(os.path.join(ROOT, 'icons', s + '.png'), os.path.join(d, 'icons', s + '.png'))
    for f in ('rli-data.js', 'rli-engine.js', 'rli-suggest.js', 'rli-words.js', 'rli-hub-keys.js', 'rli-hub.js'):
        shutil.copy(os.path.join(ROOT, 'shared', f), d)
    os.makedirs(os.path.join(d, 'fonts'))
    for f in ('RLISans-Regular.woff2', 'OFL.txt'):
        shutil.copy(os.path.join(ROOT, 'fonts', f), os.path.join(d, 'fonts', f))
    shutil.copy(os.path.join(ROOT, 'LICENSE.txt'), d)


def web(target):
    d = os.path.join(DIST, target)
    os.makedirs(d)
    copy_common(d)
    for f in ('content.js', 'background.js', 'popup.html', 'popup.js'):
        shutil.copy(os.path.join(ROOT, 'web-extension', 'src', f), d)
    # keyboard name this package reports to the RLI Keyboard Hub (chromium, firefox or safari)
    open(os.path.join(d, 'rli-target.js'), 'w').write(f"var RLI_TARGET = '{target}';\n")
    BG = ['rli-words.js', 'rli-target.js', 'rli-hub-keys.js', 'rli-hub.js', 'background.js']
    m = base()
    if target == 'firefox':
        m['background'] = {'scripts': BG}
        # Firefox asks the person at install: anonymous counts (technical data and country) are optional,
        # off unless they agree.
        m['browser_specific_settings'] = {
            'gecko': {
                'id': 'rli-rohingya-phonetic@rohingyalanguageinstitute.org',
                'strict_min_version': '142.0',
                'data_collection_permissions': {
                    'required': ['none'],
                    'optional': ['technicalAndInteraction', 'locationInfo'],
                },
            }
        }
    elif target == 'safari':
        m['background'] = {'scripts': BG, 'persistent': False}
        m['browser_specific_settings'] = {'safari': {'strict_min_version': '16.4'}}
    else:
        m['background'] = {'service_worker': 'background.js'}
        m['minimum_chrome_version'] = '111'
    json.dump(m, open(os.path.join(d, 'manifest.json'), 'w'), indent=2, ensure_ascii=False)
    return d


def chromeos():
    d = os.path.join(DIST, 'chromeos-ime')
    os.makedirs(d)
    copy_common(d)
    shutil.copy(os.path.join(ROOT, 'chromeos-ime', 'background.js'), d)
    m = json.load(open(os.path.join(ROOT, 'chromeos-ime', 'manifest.json')))
    m['version'] = VERSION
    json.dump(m, open(os.path.join(d, 'manifest.json'), 'w'), indent=2, ensure_ascii=False)
    return d


def zipdir(d, name):
    z = os.path.join(DIST, name)
    with zipfile.ZipFile(z, 'w', zipfile.ZIP_DEFLATED) as f:
        for r, _, fs in os.walk(d):
            for x in sorted(fs):
                p = os.path.join(r, x)
                f.write(p, os.path.relpath(p, d))
    return z


for t, zname in (
    ('chromium', 'RLI-Rohingya-Phonetic-%s-chrome-edge-brave-opera-vivaldi.zip'),
    ('firefox', 'RLI-Rohingya-Phonetic-%s-firefox.zip'),
    ('safari', 'RLI-Rohingya-Phonetic-%s-safari-source.zip'),
):
    print(zipdir(web(t), zname % VERSION))
print(zipdir(chromeos(), f'RLI-Rohingya-Phonetic-{VERSION}-chromeos-input-method.zip'))
