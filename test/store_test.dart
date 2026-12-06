import 'package:flowbank/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppStore s;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    s = AppStore();
    await s.load();
  });

  Goal makeGoal({int coins = 15}) {
    final g = Goal(id: s.newId(), title: 'Plugga i 30 minuter', coins: coins, createdAt: s.now());
    s.saveGoal(g);
    return g;
  }

  test('Test 3: slutföra mål ger mynt och XP', () {
    final g = makeGoal();
    final r = s.complete(g);
    expect(r.ok, true);
    expect(s.balance, 15);
    expect(s.xp, 5);
    expect(s.completedOn(s.now()), 1);
  });

  test('Test 4: samma mål ger aldrig dubbla mynt', () {
    final g = makeGoal();
    s.complete(g);
    s.complete(g);
    s.complete(g);
    expect(s.balance, 15);
    expect(s.completions.length, 1);
  });

  test('Ångra slutförande drar tillbaka mynt och XP', () {
    final g = makeGoal();
    s.complete(g);
    expect(s.undo(g).ok, true);
    expect(s.balance, 0);
    expect(s.xp, 0);
    expect(s.txs.last.type, 'completion_reversal');
  });

  test('Test 6: lösa in belöning', () {
    final g = makeGoal(coins: 40);
    s.complete(g);
    final r = Reward(id: s.newId(), title: 'Filmkväll', cost: 30, createdAt: s.now());
    s.saveReward(r);
    expect(s.redeem(r).ok, true);
    expect(s.balance, 10);
    expect(s.txs.last.amount, -30);
  });

  test('Test 7: otillräckligt saldo nekas', () {
    final g = makeGoal(coins: 10);
    s.complete(g);
    final r = Reward(id: s.newId(), title: 'Filmkväll', cost: 30, createdAt: s.now());
    s.saveReward(r);
    final res = s.redeem(r);
    expect(res.ok, false);
    expect(s.balance, 10);
  });

  test('Test 8: data finns kvar efter omstart', () async {
    final g = makeGoal();
    s.complete(g);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final s2 = AppStore();
    await s2.load();
    expect(s2.goals.length, 1);
    expect(s2.balance, 15);
  });

  test('Streakbonus betalas bara en gång per sjudagarsmilstolpe', () {
    var day = DateTime(2026, 12, 1, 9);
    s.now = () => day;
    final g = Goal(id: s.newId(), title: 'Läsa', coins: 10, createdAt: day);
    s.saveGoal(g);
    for (var i = 0; i < 7; i++) {
      day = DateTime(2026, 12, 1 + i, 9);
      s.complete(g);
    }
    expect(s.streak(g), 7);
    expect(s.balance, 7 * 10 + 5);
    s.complete(g); // samma dag igen
    expect(s.balance, 7 * 10 + 5);
  });
}
