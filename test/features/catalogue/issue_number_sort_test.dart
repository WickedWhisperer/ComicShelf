import 'package:comic_shelf/features/catalogue/domain/issue_number_sort.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sorts common numeric, decimal, suffix and annual issue labels', () {
    expect(issueNumberSortValue('2'), 2);
    expect(issueNumberSortValue('10'), 10);
    expect(issueNumberSortValue('1.5'), 1.5);
    expect(issueNumberSortValue('1A'), 1);
    expect(issueNumberSortValue('Annual 2'), 1000002);
    expect(issueNumberSortValue('-1'), -1);
    expect(issueNumberSortValue('Special'), isNull);
  });
}
