#!/usr/bin/env python3
"""
[EN] One-off, re-runnable rename of the KKJSBridge port: files, folders, classes, functions, macros and category
[EN] methods get the CYL / cyl_ prefix. Strings shared with JavaScript pages stay unchanged (see PROTECTED).
[CN] KKJSBridge 移植的一次性改名脚本（可重复运行）：文件、文件夹、类、函数、宏与分类方法改为 CYL / cyl_ 前缀；
[CN] 与网页 JavaScript 共享的字符串保持不变（见 PROTECTED）。
Usage: python3 scripts/rename-kk-to-cyl.py   (from the repository root)
"""
import os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)

# [EN] Wire strings between our JS and native code, and JS globals used by existing H5 pages.
PROTECTED = [
    'KKJSBridge-RequestId',
    '@"KKJSBridge"',
    '@"KKJSBridgeMessage"',
    'window._KKJSBridgeXHR',
    'window.KKJSBridge',
]
REPLACEMENTS = [
    ('KKJSBridgeDemo', 'CYLWebViewControllerDemo'),
    ('KKJSBridge', 'CYLJSBridge'),
    ('KKWebView', 'CYLWebView'),
    ('KKAjax', 'CYLAjax'),
    (r'\bkk_', 'cyl_'),
    ('setKk_', 'setCyl_'),
    ('KKJS_', 'CYLJS_'),
]
TEXT_EXT = {'.h', '.m', '.pbxproj', '.xcworkspacedata', '.xcscheme', '.plist', '.podspec', '.storyboard', '.js', '.json'}
TEXT_NAMES = {'Podfile'}
SKIP_DIRS = {'.git', 'node_modules', 'Pods', 'issues', 'docs', 'CYLWebViewControllerExample', 'scripts'}

def convert(text):
    for i, p in enumerate(PROTECTED):
        text = text.replace(p, '\x00%d\x00' % i)
    for old, new in REPLACEMENTS:
        # [EN] Entries that start with \b are regular expressions (word boundary), the rest are plain text.
        # [CN] 以 \b 开头的条目是正则表达式（单词边界），其余是普通文本。
        if old.startswith('\\b'):
            text = re.sub(old, new, text)
        else:
            text = text.replace(old, new)
    for i, p in enumerate(PROTECTED):
        text = text.replace('\x00%d\x00' % i, p)
    return text

def is_text(path):
    name = os.path.basename(path)
    return name in TEXT_NAMES or os.path.splitext(name)[1] in TEXT_EXT

def walk():
    for top, dirs, files in os.walk('.', topdown=True):
        dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
        for f in files:
            if not f.startswith('._'):
                yield os.path.join(top, f)

# 1. contents (TS sources keep their JS identifiers; only import paths of renamed files change)
for path in list(walk()):
    if path.endswith('.ts') or '/TS/src/' in path:
        if path.endswith('.ts'):
            s = open(path, encoding='utf-8').read()
            t = re.sub(r'(from\s+"[^"]*/)KKJSBridge', r'\1CYLJSBridge', s)
            if t != s:
                open(path, 'w', encoding='utf-8').write(t)
        continue
    if '/TS/' in path and path.endswith('.js'):
        if 'rollup' not in path:
            continue  # built bundles: rebuilt from TS/src
    if not is_text(path):
        continue
    s = open(path, encoding='utf-8', errors='surrogateescape').read()
    t = convert(s)
    if t != s:
        open(path, 'w', encoding='utf-8', errors='surrogateescape').write(t)

# 2. names, deepest first
paths = []
for top, dirs, files in os.walk('.', topdown=False):
    if any(part in SKIP_DIRS for part in top.split(os.sep)):
        continue
    for n in files + dirs:
        if n.startswith('._') or n in SKIP_DIRS:
            continue
        new = convert(n)
        if new != n:
            paths.append((os.path.join(top, n), os.path.join(top, new)))
for old, new in paths:
    if os.path.exists(new):
        sys.exit('collision: %s' % new)
    tracked = subprocess.run(['git', 'ls-files', '--error-unmatch', old], capture_output=True).returncode == 0
    if tracked:
        subprocess.run(['git', 'mv', old, new], check=True)
    else:
        os.rename(old, new)
print('renamed %d paths' % len(paths))
