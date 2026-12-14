import 'dart:convert';
import 'dart:io';

import 'package:cyl_web_view_controller_example/cyl_example_data.dart';
import 'package:cyl_web_view_controller_example/main.dart';
import 'package:flutter_test/flutter_test.dart';

/// [EN] The files of Example-Shared themselves, read from the repository (`flutter test` runs in the example folder).
/// [CN] 直接从仓库读取 Example-Shared 的文件（`flutter test` 在示例目录中运行）。
Map<String, Object?> shared(String path) =>
    (jsonDecode(File('../../../Example-Shared/$path').readAsStringSync()) as Map).cast<String, Object?>();

void main() {
  final catalog = CYLExampleCatalog.fromJson(shared('catalog/cyl_webview_catalog.json'));

  test('the shared tab bar configuration names the five pages of the design', () {
    final pages = cylPageIdentifiers(shared('Configurations/cyl_tabbar_configuration.json'));
    expect(pages.tabs, ['browser', 'demos', 'events', 'about']);
    expect(pages.plus, 'selfcheck');
  });

  test('the catalog becomes one section per catalog section, folded after foldRows rows', () {
    expect(catalog.foldRows, 3);
    expect(catalog.sections.map((section) => section.title), ['Calls', 'Network hooks', 'Failures and origins']);
    expect(catalog.tags, hasLength(9));
    expect(catalog.tags.first.page, 'web/index.html#call');
    final configuration = catalog.configuration;
    expect(configuration['defaultVisibleRows'], 3);
    expect(configuration['foldControl'], {'position': 'tail', 'content': 'icon'});
    final sections = configuration['sections'] as List;
    expect(sections, hasLength(3));
    expect(((sections.first as Map)['items'] as List).first,
        {'title': 'call', 'subtitle': 'Page calls a native module and gets the answer in a callback'});
  });

  test('a row with native is skipped, and a section left empty is dropped', () {
    final skipped = CYLExampleCatalog.fromJson({
      'sections': [
        {
          'title': 'Calls',
          'items': [
            {'title': 'call', 'page': 'web/index.html#call'},
            {'title': 'browser', 'native': 'browser.tabBar'},
          ],
        },
        {
          'title': 'Browser',
          'items': [
            {'title': 'browser', 'native': 'browser.tabBar'},
            {'title': 'browser (search bar)', 'native': 'browser.searchBar'},
          ],
        },
      ],
    });
    expect(skipped.sections.map((section) => section.title), ['Calls']);
    expect(skipped.tags.map((tag) => tag.title), ['call']);
    expect(catalog.tags.every((tag) => tag.page != null), isTrue);
  });

  test('a tag list has the default style with the default Liquid Glass and no other look key', () {
    final configuration = cylExampleTagList(const [
      CYLExampleTagSection('Empty', []),
      CYLExampleTagSection('One', [CYLExampleTag('a')]),
    ]);
    expect(configuration['style'], {'backgroundStyle': 'liquidGlass', 'sectionBackgroundStyle': 'liquidGlass'});
    expect(configuration.keys, unorderedEquals(['selectionMode', 'longPressAction', 'style', 'sections']));
    expect(configuration['sections'], [
      {
        'title': 'One',
        'items': [
          {'title': 'a'},
        ],
      },
    ]);
  });

  test('a popular address without a scheme is a file of Example-Shared in the assets', () {
    expect(cylPopularAddresses(shared('catalog/cyl_webview_addresses.json')), [
      'file:///android_asset/web/index.html',
      'http://localhost:8765/index.html',
      'http://localhost:8765/tall.html',
      'https://example.com',
    ]);
  });

  test('the About search lists only the catalog titles that contain the text, any case', () {
    const about = [CYLExampleTag('version 1.0.0')];
    expect(cylAboutSections(about, catalog.tags, ' ').map((section) => section.title), ['About', 'Catalog']);
    final cookie = cylAboutSections(about, catalog.tags, 'CO');
    expect(cookie.single.title, 'Catalog');
    expect(cookie.single.tags.map((tag) => tag.title), ['Cookie']);
    expect(cylShownSections(cylAboutSections(about, catalog.tags, 'cozzz')), isEmpty);
    expect(cylAboutSections(about, catalog.tags, 'version').single.tags, isEmpty);
  });

  test('the check list has one tag per check and the pass count in its title', () {
    final section = cylCheckListSections({'globals': true, 'cookie': false, 'note': 'text'}).single;
    expect(section.title, 'Self-check: 1 of 2 passed');
    expect(section.tags.map((tag) => '${tag.title} ${tag.subtitle} ${tag.image}'),
        ['globals globals: passed cyl_check_passed', 'cookie cookie: failed cyl_check_failed']);
  });
}
