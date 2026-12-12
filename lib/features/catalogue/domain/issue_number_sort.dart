double? issueNumberSortValue(String displayNumber) {
  final value = displayNumber.trim().toLowerCase();
  final annual = RegExp(r'^annual\s+(-?\d+(?:\.\d+)?)').firstMatch(value);
  if (annual != null) {
    final number = double.tryParse(annual.group(1)!);
    return number == null ? null : 1000000 + number;
  }
  final special = RegExp(r'^(?:special|one-shot)\s+(-?\d+(?:\.\d+)?)')
      .firstMatch(value);
  if (special != null) {
    final number = double.tryParse(special.group(1)!);
    return number == null ? null : 2000000 + number;
  }
  final regular = RegExp(r'^(-?\d+(?:\.\d+)?)').firstMatch(value);
  return regular == null ? null : double.tryParse(regular.group(1)!);
}
