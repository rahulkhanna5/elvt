/// First pass over posts and messages. It only flags; a person decides.
const _rules = <String, List<String>>{
  'Abuse or bullying': ['idiot', 'stupid', 'loser', 'worthless', 'shut up', 'pathetic', 'fatso', 'ugly', 'moron', 'hate you', 'bewakoof', 'gadha', 'nalayak'],
  'Threat': ['kill you', 'hurt you', 'beat you up', 'find you', 'you will regret'],
  'Unsafe advice': ['steroid', 'dnp', 'clenbuterol', 'trenbolone', 'stop your insulin', 'stop your medicine', 'dont eat for', "don't eat for", 'dry fast for'],
  'Sexual harassment': ['send nudes', 'sexy pic', 'nude'],
  'Moving money off the app': ['pay me directly', 'gpay me', 'western union'],
};

String? flagText(String text) {
  final t = ' ${text.toLowerCase().replaceAll(RegExp(r"[^a-z' ]"), ' ').replaceAll(RegExp(' +'), ' ')} ';
  for (final r in _rules.entries) {
    for (final w in r.value) {
      if (RegExp('(?<![a-z])${RegExp.escape(w)}s?(?![a-z])').hasMatch(t)) return r.key;
    }
  }
  return null;
}

const reportReasons = ['Abuse or bullying', 'Threat', 'Sexual harassment', 'Unsafe advice', 'Fake trainer', 'Spam', 'Something else'];
