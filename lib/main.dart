// FlowBank - hela appen i en fil.
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ======================= models =======================

const goalIcons = <IconData>[
  Icons.menu_book,
  Icons.cleaning_services,
  Icons.fitness_center,
  Icons.school,
  Icons.work_outline,
  Icons.home_outlined,
  Icons.star_outline,
];
const goalIconNames = ['Bok', 'Städning', 'Träning', 'Studier', 'Arbete', 'Hem', 'Annat'];

const rewardIcons = <IconData>[
  Icons.sports_esports,
  Icons.movie_outlined,
  Icons.free_breakfast_outlined,
  Icons.people_outline,
  Icons.card_giftcard,
  Icons.icecream_outlined,
  Icons.music_note,
];
const rewardCategories = ['Underhållning', 'Pauser', 'Socialt', 'Egna belöningar'];

const weekdayNames = ['måndag', 'tisdag', 'onsdag', 'torsdag', 'fredag', 'lördag', 'söndag'];
const weekdayLetters = ['M', 'T', 'O', 'T', 'F', 'L', 'S'];
const monthNames = [
  'januari', 'februari', 'mars', 'april', 'maj', 'juni',
  'juli', 'augusti', 'september', 'oktober', 'november', 'december'
];

String two(int n) => n.toString().padLeft(2, '0');
String dayKey(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
String niceTime(DateTime t) => '${t.day} ${monthNames[t.month - 1]} ${two(t.hour)}:${two(t.minute)}';

class Goal {
  String id, title, desc, type; // type: daily | days | once
  int icon, coins, xp;
  List<int> days; // 1 = måndag ... 7 = söndag
  String? onceDate;
  DateTime createdAt;

  Goal({
    required this.id,
    required this.title,
    this.desc = '',
    this.icon = 0,
    this.coins = 10,
    this.xp = 5,
    this.type = 'daily',
    this.days = const [],
    this.onceDate,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'desc': desc,
        'icon': icon,
        'coins': coins,
        'xp': xp,
        'type': type,
        'days': days,
        'onceDate': onceDate,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Goal.fromJson(Map<String, dynamic> j) => Goal(
        id: j['id'],
        title: j['title'],
        desc: j['desc'] ?? '',
        icon: j['icon'] ?? 0,
        coins: j['coins'] ?? 10,
        xp: j['xp'] ?? 5,
        type: j['type'] ?? 'daily',
        days: List<int>.from(j['days'] ?? []),
        onceDate: j['onceDate'],
        createdAt: DateTime.parse(j['createdAt']),
      );
}

class Completion {
  String id, goalId, date;
  DateTime at;
  int coins, xp;

  Completion({
    required this.id,
    required this.goalId,
    required this.date,
    required this.at,
    required this.coins,
    required this.xp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'goalId': goalId,
        'date': date,
        'at': at.toIso8601String(),
        'coins': coins,
        'xp': xp,
      };

  factory Completion.fromJson(Map<String, dynamic> j) => Completion(
        id: j['id'],
        goalId: j['goalId'],
        date: j['date'],
        at: DateTime.parse(j['at']),
        coins: j['coins'],
        xp: j['xp'],
      );
}

class Reward {
  String id, title, desc, category;
  int icon, cost, count;
  DateTime createdAt;
  DateTime? lastRedeemed;

  Reward({
    required this.id,
    required this.title,
    this.desc = '',
    this.icon = 0,
    this.category = 'Egna belöningar',
    this.cost = 20,
    this.count = 0,
    required this.createdAt,
    this.lastRedeemed,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'desc': desc,
        'category': category,
        'icon': icon,
        'cost': cost,
        'count': count,
        'createdAt': createdAt.toIso8601String(),
        'lastRedeemed': lastRedeemed?.toIso8601String(),
      };

  factory Reward.fromJson(Map<String, dynamic> j) => Reward(
        id: j['id'],
        title: j['title'],
        desc: j['desc'] ?? '',
        category: j['category'] ?? 'Egna belöningar',
        icon: j['icon'] ?? 0,
        cost: j['cost'] ?? 20,
        count: j['count'] ?? 0,
        createdAt: DateTime.parse(j['createdAt']),
        lastRedeemed: j['lastRedeemed'] == null ? null : DateTime.parse(j['lastRedeemed']),
      );
}

/// type: goal_reward | reward_redemption | streak_bonus | completion_reversal
class Tx {
  String id, type, desc;
  int amount;
  String? goalId, rewardId;
  DateTime at;

  Tx({
    required this.id,
    required this.type,
    required this.amount,
    required this.desc,
    this.goalId,
    this.rewardId,
    required this.at,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'amount': amount,
        'desc': desc,
        'goalId': goalId,
        'rewardId': rewardId,
        'at': at.toIso8601String(),
      };

  factory Tx.fromJson(Map<String, dynamic> j) => Tx(
        id: j['id'],
        type: j['type'],
        amount: j['amount'],
        desc: j['desc'],
        goalId: j['goalId'],
        rewardId: j['rewardId'],
        at: DateTime.parse(j['at']),
      );
}

// ======================= store =======================



/// Resultat av en handling som kan lyckas eller misslyckas.
class Outcome {
  final String? error;
  final int coins, bonus, level;
  final bool levelUp, allDone;
  const Outcome({
    this.error,
    this.coins = 0,
    this.bonus = 0,
    this.level = 1,
    this.levelUp = false,
    this.allDone = false,
  });
  bool get ok => error == null;
}

/// Gör att alla widgets kan läsa och lyssna på appens data.
class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child})
      : super(notifier: store);
  static AppStore of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

/// All appdata + all logik för mynt, XP, streaks och statistik.
/// Saldot räknas alltid ut från transaktionshistoriken.
class AppStore extends ChangeNotifier {
  static const prefsKey = 'flowbank_v1';

  bool loaded = false, onboarded = false, animations = true;
  String name = '';
  ThemeMode themeMode = ThemeMode.system;

  final goals = <Goal>[];
  final rewards = <Reward>[];
  final completions = <Completion>[];
  final txs = <Tx>[];
  final bonusPaid = <String>{};
  final skips = <String>{}; // "goalId:datum" = borttaget för just den dagen

  /// Kan bytas ut i tester.
  DateTime Function() now = DateTime.now;
  int _seq = 0;
  String newId() => '${DateTime.now().microsecondsSinceEpoch}_${_seq++}';

  // ---------- Lagring ----------
  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(prefsKey);
      if (raw != null) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        onboarded = j['onboarded'] ?? false;
        name = j['name'] ?? '';
        themeMode = ThemeMode.values[j['theme'] ?? 0];
        animations = j['animations'] ?? true;
        goals.addAll((j['goals'] as List? ?? []).map((e) => Goal.fromJson(e)));
        rewards.addAll((j['rewards'] as List? ?? []).map((e) => Reward.fromJson(e)));
        completions.addAll((j['completions'] as List? ?? []).map((e) => Completion.fromJson(e)));
        txs.addAll((j['txs'] as List? ?? []).map((e) => Tx.fromJson(e)));
        bonusPaid.addAll(List<String>.from(j['bonusPaid'] ?? []));
        skips.addAll(List<String>.from(j['skips'] ?? []));
      }
    } catch (_) {
      // Skadad data ska aldrig krascha appen.
    }
    loaded = true;
    notifyListeners();
  }

  Map<String, dynamic> toMap() => {
        'onboarded': onboarded,
        'name': name,
        'theme': themeMode.index,
        'animations': animations,
        'goals': goals.map((e) => e.toJson()).toList(),
        'rewards': rewards.map((e) => e.toJson()).toList(),
        'completions': completions.map((e) => e.toJson()).toList(),
        'txs': txs.map((e) => e.toJson()).toList(),
        'bonusPaid': bonusPaid.toList(),
        'skips': skips.toList(),
      };

  String exportJson() => const JsonEncoder.withIndent('  ').convert(toMap());

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(prefsKey, jsonEncode(toMap()));
    } catch (_) {}
  }

  void _commit() {
    _save();
    notifyListeners();
  }

  Future<void> resetAll() async {
    goals.clear();
    rewards.clear();
    completions.clear();
    txs.clear();
    bonusPaid.clear();
    skips.clear();
    name = '';
    onboarded = false;
    themeMode = ThemeMode.system;
    animations = true;
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(prefsKey);
    } catch (_) {}
    notifyListeners();
  }

  // ---------- Profil ----------
  void finishOnboarding(String n) {
    name = n.trim();
    onboarded = true;
    _commit();
  }

  void setName(String n) {
    name = n.trim();
    _commit();
  }

  void setTheme(ThemeMode m) {
    themeMode = m;
    _commit();
  }

  void setAnimations(bool v) {
    animations = v;
    _commit();
  }

  // ---------- Saldo, XP, nivå (alltid härledda) ----------
  int get balance => txs.fold<int>(0, (s, t) => s + t.amount);
  int get earned =>
      txs.where((t) => t.type != 'reward_redemption').fold<int>(0, (s, t) => s + t.amount);
  int get spent =>
      -txs.where((t) => t.type == 'reward_redemption').fold<int>(0, (s, t) => s + t.amount);
  int get xp => completions.fold<int>(0, (s, c) => s + c.xp);
  int get level => xp ~/ 100 + 1;
  int get xpInLevel => xp % 100;

  // ---------- Mål ----------
  bool scheduled(Goal g, DateTime d) {
    final k = dayKey(d);
    if (k.compareTo(dayKey(g.createdAt)) < 0) return false;
    if (skips.contains('${g.id}:$k')) return false;
    switch (g.type) {
      case 'once':
        return g.onceDate == k;
      case 'days':
        return g.days.contains(d.weekday);
      default:
        return true;
    }
  }

  List<Goal> goalsFor(DateTime d) => goals.where((g) => scheduled(g, d)).toList();

  bool isDone(Goal g, DateTime d) {
    final k = dayKey(d);
    return completions.any((c) => c.goalId == g.id && c.date == k);
  }

  void saveGoal(Goal g) {
    final i = goals.indexWhere((x) => x.id == g.id);
    if (i >= 0) {
      goals[i] = g;
    } else {
      goals.add(g);
    }
    _commit();
  }

  void deleteGoal(Goal g) {
    goals.removeWhere((x) => x.id == g.id);
    _commit();
  }

  void skipToday(Goal g) {
    if (isDone(g, now())) return;
    skips.add('${g.id}:${dayKey(now())}');
    _commit();
  }

  int earnedOn(DateTime d) {
    final k = dayKey(d);
    final v = txs
        .where((t) => t.type != 'reward_redemption' && dayKey(t.at) == k)
        .fold<int>(0, (s, t) => s + t.amount);
    return max(0, v);
  }

  int completedOn(DateTime d) {
    final k = dayKey(d);
    return completions.where((c) => c.date == k).length;
  }

  Outcome complete(Goal g) {
    final d = now();
    if (!scheduled(g, d)) return const Outcome(error: 'Målet är inte planerat idag.');
    if (isDone(g, d)) return const Outcome(error: 'Målet är redan slutfört idag.');
    final lvBefore = level;
    completions.add(Completion(
        id: newId(), goalId: g.id, date: dayKey(d), at: d, coins: g.coins, xp: g.xp));
    txs.add(Tx(
        id: newId(),
        type: 'goal_reward',
        amount: g.coins,
        desc: 'Slutförde ${g.title}',
        goalId: g.id,
        at: d));
    var bonus = 0;
    if (g.type != 'once') {
      final s = streak(g);
      final k = '${g.id}:$s';
      if (s > 0 && s % 7 == 0 && !bonusPaid.contains(k)) {
        bonusPaid.add(k);
        bonus = 5;
        txs.add(Tx(
            id: newId(),
            type: 'streak_bonus',
            amount: 5,
            desc: 'Streakbonus: ${g.title}',
            goalId: g.id,
            at: d));
      }
    }
    _commit();
    final all = goalsFor(d).every((x) => isDone(x, d));
    return Outcome(coins: g.coins, bonus: bonus, levelUp: level > lvBefore, level: level, allDone: all);
  }

  Outcome undo(Goal g) {
    final d = now();
    final k = dayKey(d);
    final i = completions.indexWhere((c) => c.goalId == g.id && c.date == k);
    if (i < 0) return const Outcome(error: 'Målet är inte slutfört.');
    final c = completions[i];
    if (balance - c.coins < 0) {
      return const Outcome(
          error: 'Du kan inte ångra – mynten har redan använts till en belöning.');
    }
    completions.removeAt(i);
    txs.add(Tx(
        id: newId(),
        type: 'completion_reversal',
        amount: -c.coins,
        desc: 'Ångrade ${g.title}',
        goalId: g.id,
        at: d));
    _commit();
    return const Outcome();
  }

  // ---------- Streaks ----------
  int streak(Goal g) {
    if (g.type == 'once') return 0;
    var d = dateOnly(now());
    var n = 0;
    var first = true;
    final start = dayKey(g.createdAt);
    for (var i = 0; i < 800; i++) {
      if (dayKey(d).compareTo(start) < 0) break;
      if (scheduled(g, d)) {
        if (isDone(g, d)) {
          n++;
        } else if (!first) {
          break;
        }
      }
      first = false;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  int bestStreak(Goal g) {
    if (g.type == 'once') return 0;
    var d = dateOnly(g.createdAt);
    final end = dateOnly(now());
    var run = 0, best = 0;
    while (!d.isAfter(end)) {
      if (scheduled(g, d)) {
        if (isDone(g, d)) {
          run++;
          if (run > best) best = run;
        } else if (dayKey(d) != dayKey(end)) {
          run = 0;
        }
      }
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return best;
  }

  int get bestStreakOverall => goals.fold<int>(0, (m, g) => max(m, bestStreak(g)));

  // ---------- Belöningar ----------
  void saveReward(Reward r) {
    final i = rewards.indexWhere((x) => x.id == r.id);
    if (i >= 0) {
      rewards[i] = r;
    } else {
      rewards.add(r);
    }
    _commit();
  }

  void deleteReward(Reward r) {
    rewards.removeWhere((x) => x.id == r.id);
    _commit();
  }

  Outcome redeem(Reward r) {
    if (balance < r.cost) return Outcome(error: 'Du saknar ${r.cost - balance} mynt.');
    final d = now();
    txs.add(Tx(
        id: newId(),
        type: 'reward_redemption',
        amount: -r.cost,
        desc: 'Löste in ${r.title}',
        rewardId: r.id,
        at: d));
    r.lastRedeemed = d;
    r.count++;
    _commit();
    return const Outcome();
  }

  // ---------- Statistik ----------
  List<DateTime> weekDays() {
    final n = now();
    return List.generate(7, (i) => DateTime(n.year, n.month, n.day - (n.weekday - 1) + i));
  }

  List<DateTime> monthDays() {
    final n = now();
    final count = DateTime(n.year, n.month + 1, 0).day;
    return List.generate(count, (i) => DateTime(n.year, n.month, i + 1));
  }
}

// ======================= theme =======================

class C {
  static const bg = Color(0xFFF6F8FB);
  static const navy = Color(0xFF172B4D);
  static const green = Color(0xFF36C98F);
  static const greenLight = Color(0xFFE9F8F0);
  static const gold = Color(0xFFF4C542);
  static const goldLight = Color(0xFFFFF8E5);
  static const goldDark = Color(0xFF9A7410);
  static const text = Color(0xFF182230);
  static const sub = Color(0xFF7B8794);
  static const line = Color(0xFFE8EDF2);
  static const red = Color(0xFFE85D5D);
}

/// Färger som anpassar sig efter ljust/mörkt läge.
extension Pal on BuildContext {
  bool get dark => Theme.of(this).brightness == Brightness.dark;
  Color get bgC => dark ? const Color(0xFF0E1522) : C.bg;
  Color get cardC => dark ? const Color(0xFF182335) : Colors.white;
  Color get textC => dark ? const Color(0xFFEAF0F7) : C.text;
  Color get subC => dark ? const Color(0xFF9AA7B6) : C.sub;
  Color get lineC => dark ? const Color(0xFF263449) : C.line;
  Color get strongC => dark ? Colors.white : C.navy;
  Color get goldBg => dark ? const Color(0xFF3A3220) : C.goldLight;
  Color get greenBg => dark ? const Color(0xFF16322A) : C.greenLight;
  Color get goldText => dark ? C.gold : C.goldDark;
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final card = dark ? const Color(0xFF182335) : Colors.white;
  final text = dark ? const Color(0xFFEAF0F7) : C.text;
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    scaffoldBackgroundColor: dark ? const Color(0xFF0E1522) : C.bg,
    colorScheme: ColorScheme.fromSeed(seedColor: C.green, brightness: b)
        .copyWith(surface: card, surfaceTint: Colors.transparent),
    textTheme: Typography.material2021().black.apply(
          bodyColor: text,
          displayColor: text,
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: dark ? Colors.white : C.navy,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: dark ? const Color(0xFF16322A) : C.greenLight,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF223049) : const Color(0xFFF1F4F8),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
  );
}

// ======================= widgets =======================



// ---------- Kort och knappar ----------

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    return Container(
      decoration: BoxDecoration(
        color: color ?? context.cardC,
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(context.dark ? 0 : 16),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color color;
  const PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.color = C.green,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }
}

class CoinIcon extends StatelessWidget {
  final double size;
  const CoinIcon({super.key, this.size = 20});
  @override
  Widget build(BuildContext context) =>
      Icon(Icons.monetization_on, color: C.gold, size: size);
}

class Avatar extends StatelessWidget {
  final String name;
  final double size;
  const Avatar({super.key, required this.name, this.size = 44});
  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? '?' : name[0].toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: C.navy, shape: BoxShape.circle),
      child: Text(initial,
          style: TextStyle(
              color: Colors.white, fontSize: size * 0.42, fontWeight: FontWeight.w700)),
    );
  }
}

class FlowLogo extends StatelessWidget {
  final double size;
  const FlowLogo({super.key, this.size = 84});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: C.navy,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Center(
        child: Container(
          width: size * 0.58,
          height: size * 0.58,
          decoration: const BoxDecoration(color: C.gold, shape: BoxShape.circle),
          child: Icon(Icons.autorenew, color: C.green, size: size * 0.4),
        ),
      ),
    );
  }
}

class CoinStepper extends StatelessWidget {
  final int value, step, min, max;
  final ValueChanged<int> onChanged;
  const CoinStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.step = 5,
    this.min = 5,
    this.max = 1000,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: context.goldBg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            onPressed: value - step >= min ? () => onChanged(value - step) : null,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          Row(children: [
            const CoinIcon(size: 24),
            const SizedBox(width: 8),
            Text('$value MYNT',
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700, color: context.strongC)),
          ]),
          IconButton(
            onPressed: value + step <= max ? () => onChanged(value + step) : null,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(text,
                style: TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w600, color: context.strongC)),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title, text;
  const EmptyState({super.key, required this.icon, required this.title, required this.text});
  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(28),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            Icon(icon, size: 40, color: context.subC),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w600, color: context.strongC)),
            const SizedBox(height: 6),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: context.subC)),
          ],
        ),
      ),
    );
  }
}

// ---------- Cirkulär framstegsmätare ----------

class _RingPainter extends CustomPainter {
  final double v;
  final Color track, color;
  _RingPainter(this.v, this.track, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(rect, 0, 2 * pi, false, p);
    if (v > 0) {
      p.color = color;
      canvas.drawArc(rect, -pi / 2, 2 * pi * v, false, p);
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.color != color;
}

class ProgressRing extends StatelessWidget {
  final double value, size;
  final Color track, color;
  final Widget? child;
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 110,
    this.track = const Color(0x33FFFFFF),
    this.color = C.green,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final anim = StoreScope.of(context).animations;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: Duration(milliseconds: anim ? 700 : 0),
      curve: Curves.easeOutCubic,
      builder: (c, v, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(v, track, color),
          child: Center(child: child),
        ),
      ),
    );
  }
}

/// Siffra som räknar upp/ner mjukt när värdet ändras.
class AnimatedCount extends StatelessWidget {
  final int value;
  final TextStyle style;
  const AnimatedCount(this.value, {super.key, required this.style});
  @override
  Widget build(BuildContext context) {
    final anim = StoreScope.of(context).animations;
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: value),
      duration: Duration(milliseconds: anim ? 600 : 0),
      builder: (c, v, _) => Text('$v', style: style),
    );
  }
}

// ---------- Dialoger och återkoppling ----------

Future<bool> confirm(BuildContext c, String title, String text, String yes) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Avbryt')),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(yes)),
      ],
    ),
  );
  return r == true;
}

void toast(BuildContext c, String msg) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 3),
    ));
}

/// Liten bekräftelseruta med animation. Slås av i inställningarna.
Future<void> celebrate(BuildContext c, String title, String text, IconData icon) async {
  final s = StoreScope.of(c);
  if (!s.animations) {
    toast(c, '$title $text');
    return;
  }
  await showGeneralDialog(
    context: c,
    barrierDismissible: true,
    barrierLabel: 'Stäng',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 400),
    pageBuilder: (d, a, b) => Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          margin: const EdgeInsets.all(32),
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: d.cardC,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(color: d.goldBg, shape: BoxShape.circle),
                child: Icon(icon, size: 40, color: C.gold),
              ),
              const SizedBox(height: 16),
              Text(title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w700, color: d.strongC)),
              const SizedBox(height: 8),
              Text(text, textAlign: TextAlign.center, style: TextStyle(color: d.subC)),
              const SizedBox(height: 20),
              PrimaryButton(label: 'Fortsätt', onPressed: () => Navigator.pop(d)),
            ],
          ),
        ),
      ),
    ),
    transitionBuilder: (d, a, b, child) => ScaleTransition(
      scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
      child: FadeTransition(opacity: a, child: child),
    ),
  );
}

// ---------- Transaktionsrad ----------

class TxTile extends StatelessWidget {
  final Tx t;
  const TxTile(this.t, {super.key});

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color bg, fg;
    switch (t.type) {
      case 'reward_redemption':
        icon = Icons.card_giftcard;
        bg = context.goldBg;
        fg = C.gold;
        break;
      case 'streak_bonus':
        icon = Icons.local_fire_department;
        bg = context.goldBg;
        fg = Colors.orange;
        break;
      case 'completion_reversal':
        icon = Icons.undo;
        bg = context.lineC;
        fg = context.subC;
        break;
      default:
        icon = Icons.check;
        bg = context.greenBg;
        fg = C.green;
    }
    final positive = t.amount >= 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(icon, color: fg, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.desc,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w600, color: context.textC)),
                Text(niceTime(t.at), style: TextStyle(fontSize: 12, color: context.subC)),
              ],
            ),
          ),
          Text(
            '${positive ? '+' : ''}${t.amount}',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: positive ? C.green : context.goldText,
            ),
          ),
        ],
      ),
    );
  }
}

// ======================= forms =======================


Future<void> showGoalForm(BuildContext c, {Goal? edit}) => showModalBottomSheet(
      context: c,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => GoalForm(edit: edit),
    );

Future<void> showRewardForm(BuildContext c, {Reward? edit}) => showModalBottomSheet(
      context: c,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => RewardForm(edit: edit),
    );

Future<void> showPlanSheet(BuildContext c) => showModalBottomSheet(
      context: c,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const PlanSheet(),
    );

Widget _label(BuildContext c, String t) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Text(t,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.strongC)),
    );

// ---------------------------------------------------------------------------
// Skapa / redigera mål
// ---------------------------------------------------------------------------
class GoalForm extends StatefulWidget {
  final Goal? edit;
  const GoalForm({super.key, this.edit});
  @override
  State<GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<GoalForm> {
  late final TextEditingController _title, _desc;
  int _icon = 0, _coins = 10;
  String _type = 'daily';
  Set<int> _days = {};
  DateTime _once = DateTime.now();
  String? _err;

  @override
  void initState() {
    super.initState();
    final e = widget.edit;
    _title = TextEditingController(text: e?.title ?? '');
    _desc = TextEditingController(text: e?.desc ?? '');
    if (e != null) {
      _icon = e.icon;
      _coins = e.coins;
      _type = e.type;
      _days = e.days.toSet();
      if (e.onceDate != null) _once = DateTime.parse(e.onceDate!);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  void _save() {
    final t = _title.text.trim();
    if (t.isEmpty) {
      setState(() => _err = 'Skriv ett namn på målet.');
      return;
    }
    if (_type == 'days' && _days.isEmpty) {
      setState(() => _err = 'Välj minst en veckodag.');
      return;
    }
    final s = StoreScope.of(context);
    final e = widget.edit;
    s.saveGoal(Goal(
      id: e?.id ?? s.newId(),
      title: t,
      desc: _desc.text.trim(),
      icon: _icon,
      coins: _coins,
      xp: e?.xp ?? 5,
      type: _type,
      days: _days.toList()..sort(),
      onceDate: _type == 'once' ? dayKey(_once) : null,
      createdAt: e?.createdAt ?? s.now(),
    ));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.edit == null ? 'Skapa ett mål' : 'Redigera mål',
                style: TextStyle(
                    fontSize: 28, fontWeight: FontWeight.w700, color: context.strongC)),
            const SizedBox(height: 4),
            Text('Vad vill du få gjort?', style: TextStyle(color: context.subC)),
            const SizedBox(height: 16),
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: 17),
              decoration: InputDecoration(hintText: 'Skriv ditt mål här', errorText: _err),
              onChanged: (_) {
                if (_err != null) setState(() => _err = null);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _desc,
              decoration: const InputDecoration(hintText: 'Beskrivning (valfritt)'),
            ),
            _label(context, 'Välj en ikon'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 0; i < goalIcons.length; i++)
                  Tooltip(
                    message: goalIconNames[i],
                    child: GestureDetector(
                      onTap: () => setState(() => _icon = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _icon == i ? C.green : context.lineC,
                        ),
                        child: Icon(goalIcons[i],
                            color: _icon == i ? Colors.white : context.subC),
                      ),
                    ),
                  ),
              ],
            ),
            _label(context, 'Hur många mynt ska du tjäna?'),
            CoinStepper(value: _coins, onChanged: (v) => setState(() => _coins = v)),
            _label(context, 'När ska målet göras?'),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'daily', label: Text('Varje dag')),
                  ButtonSegment(value: 'days', label: Text('Vissa dagar')),
                  ButtonSegment(value: 'once', label: Text('En gång')),
                ],
                selected: {_type},
                onSelectionChanged: (v) => setState(() {
                  _type = v.first;
                  _err = null;
                }),
              ),
            ),
            if (_type == 'days') ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: [
                  for (var i = 0; i < 7; i++)
                    FilterChip(
                      label: Text(weekdayLetters[i]),
                      tooltip: cap(weekdayNames[i]),
                      selected: _days.contains(i + 1),
                      showCheckmark: false,
                      onSelected: (v) => setState(() {
                        v ? _days.add(i + 1) : _days.remove(i + 1);
                        _err = null;
                      }),
                    ),
                ],
              ),
            ],
            if (_type == 'once') ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text('${_once.day} ${monthNames[_once.month - 1]} ${_once.year}'),
                onPressed: () async {
                  final today = dateOnly(StoreScope.of(context).now());
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _once.isBefore(today) ? today : _once,
                    firstDate: today,
                    lastDate: today.add(const Duration(days: 365)),
                  );
                  if (d != null) setState(() => _once = d);
                },
              ),
            ],
            const SizedBox(height: 28),
            PrimaryButton(label: 'Spara mål', onPressed: _save),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Avbryt'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Planera dagen
// ---------------------------------------------------------------------------
class PlanSheet extends StatelessWidget {
  const PlanSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final goals = s.goalsFor(s.now());
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Planera dagen',
              style: TextStyle(
                  fontSize: 28, fontWeight: FontWeight.w700, color: context.strongC)),
          const SizedBox(height: 4),
          Text('${goals.length} mål planerade idag', style: TextStyle(color: context.subC)),
          const SizedBox(height: 16),
          if (goals.isEmpty)
            const EmptyState(
              icon: Icons.event_available,
              title: 'Inget planerat än',
              text: 'Lägg till ett mål för idag.',
            ),
          for (final g in goals)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    Icon(goalIcons[g.icon.clamp(0, goalIcons.length - 1)], color: C.green),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(g.title,
                          style: TextStyle(
                              fontWeight: FontWeight.w600, color: context.textC)),
                    ),
                    IconButton(
                      tooltip: 'Redigera',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => showGoalForm(context, edit: g),
                    ),
                    if (!s.isDone(g, s.now()))
                      IconButton(
                        tooltip: 'Ta bort från idag',
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () => s.skipToday(g),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          PrimaryButton(
              label: 'Lägg till mål', icon: Icons.add, onPressed: () => showGoalForm(context)),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Spara dagens plan'),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Skapa / redigera belöning
// ---------------------------------------------------------------------------
class RewardForm extends StatefulWidget {
  final Reward? edit;
  const RewardForm({super.key, this.edit});
  @override
  State<RewardForm> createState() => _RewardFormState();
}

class _RewardFormState extends State<RewardForm> {
  late final TextEditingController _title, _desc;
  int _icon = 0, _cost = 20;
  String _cat = rewardCategories.last;
  String? _err;

  @override
  void initState() {
    super.initState();
    final e = widget.edit;
    _title = TextEditingController(text: e?.title ?? '');
    _desc = TextEditingController(text: e?.desc ?? '');
    if (e != null) {
      _icon = e.icon;
      _cost = e.cost;
      _cat = e.category;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  void _save() {
    final t = _title.text.trim();
    if (t.isEmpty) {
      setState(() => _err = 'Skriv ett namn på belöningen.');
      return;
    }
    final s = StoreScope.of(context);
    final e = widget.edit;
    s.saveReward(Reward(
      id: e?.id ?? s.newId(),
      title: t,
      desc: _desc.text.trim(),
      icon: _icon,
      category: _cat,
      cost: _cost,
      count: e?.count ?? 0,
      createdAt: e?.createdAt ?? s.now(),
      lastRedeemed: e?.lastRedeemed,
    ));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.edit == null ? 'Skapa en belöning' : 'Redigera belöning',
                style: TextStyle(
                    fontSize: 28, fontWeight: FontWeight.w700, color: context.strongC)),
            const SizedBox(height: 16),
            // Förhandsvisning
            AppCard(
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: context.goldBg, shape: BoxShape.circle),
                    child: Icon(rewardIcons[_icon], color: C.gold),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(_title.text.trim().isEmpty ? 'Din belöning' : _title.text.trim(),
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: context.textC)),
                  ),
                  const CoinIcon(),
                  const SizedBox(width: 4),
                  Text('$_cost',
                      style: TextStyle(fontWeight: FontWeight.w700, color: context.goldText)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: 'Namn, t.ex. Filmkväll', errorText: _err),
              onChanged: (_) => setState(() => _err = null),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _desc,
              decoration: const InputDecoration(hintText: 'Beskrivning (valfritt)'),
            ),
            _label(context, 'Välj en ikon'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 0; i < rewardIcons.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => _icon = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _icon == i ? C.gold : context.lineC,
                      ),
                      child: Icon(rewardIcons[i],
                          color: _icon == i ? Colors.white : context.subC),
                    ),
                  ),
              ],
            ),
            _label(context, 'Kategori'),
            Wrap(
              spacing: 8,
              children: [
                for (final c in rewardCategories)
                  ChoiceChip(
                    label: Text(c),
                    selected: _cat == c,
                    onSelected: (_) => setState(() => _cat = c),
                  ),
              ],
            ),
            _label(context, 'Pris i mynt'),
            CoinStepper(value: _cost, onChanged: (v) => setState(() => _cost = v)),
            const SizedBox(height: 28),
            PrimaryButton(label: 'Spara belöning', onPressed: _save),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Avbryt'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================= today_page =======================


class TodayPage extends StatelessWidget {
  final VoidCallback openBank;
  const TodayPage({super.key, required this.openBank});

  String _greeting(int h) => h < 10 ? 'God morgon' : (h < 18 ? 'God dag' : 'God kväll');

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final now = s.now();
    final goals = s.goalsFor(now);
    final done = goals.where((g) => s.isDone(g, now)).length;
    final total = goals.length;
    final pct = total == 0 ? 0.0 : done / total;
    final allDone = total > 0 && done == total;
    final date = '${weekdayNames[now.weekday - 1]} ${now.day} ${monthNames[now.month - 1]}'
        .toUpperCase();

    String msg;
    if (total == 0) {
      msg = 'Lägg till ett mål för att komma igång.';
    } else if (allDone) {
      msg = 'Alla dagens mål är klara!';
    } else if (done == 0) {
      msg = 'Ett litet steg räcker för att börja.';
    } else {
      msg = 'Du är på god väg!';
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(date,
                      style: TextStyle(
                          color: context.subC,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1)),
                  const SizedBox(height: 4),
                  Text('${_greeting(now.hour)}, ${s.name}!',
                      style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: context.strongC)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Avatar(name: s.name),
          ],
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: openBank,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: context.goldBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CoinIcon(size: 22),
                  const SizedBox(width: 8),
                  AnimatedCount(s.balance,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: context.strongC)),
                  Text(' MYNT',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: context.strongC)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Framstegskort
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: C.navy,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  ProgressRing(
                    value: pct,
                    child: Text('${(pct * 100).round()} %',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('DAGENS FRAMSTEG',
                            style: TextStyle(
                                color: Colors.white60,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1)),
                        const SizedBox(height: 6),
                        Text(
                          allDone
                              ? '100 % – ALLA MÅL KLARA!'
                              : (total == 0 ? 'Inga mål idag' : '$done av $total mål klara'),
                          style: const TextStyle(
                              color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(msg, style: const TextStyle(color: Colors.white70)),
                        const SizedBox(height: 8),
                        Text('Tjänat idag: ${s.earnedOn(now)} mynt',
                            style: const TextStyle(color: C.gold, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: pct),
                duration: Duration(milliseconds: s.animations ? 700 : 0),
                curve: Curves.easeOutCubic,
                builder: (c, v, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: v,
                    minHeight: 6,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation(C.green),
                  ),
                ),
              ),
            ],
          ),
        ),

        SectionTitle(
          'Dina mål',
          trailing: TextButton.icon(
            onPressed: () => showPlanSheet(context),
            icon: const Icon(Icons.edit_calendar_outlined, size: 18),
            label: const Text('Planera dagen'),
          ),
        ),
        if (goals.isEmpty)
          const EmptyState(
            icon: Icons.flag_outlined,
            title: 'Inga mål idag',
            text: 'Lägg till ditt första mål och börja tjäna mynt.',
          ),
        for (final g in goals)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GoalCard(goal: g),
          ),
        const SizedBox(height: 8),
        PrimaryButton(
          label: 'Lägg till mål',
          icon: Icons.add,
          onPressed: () => showGoalForm(context),
        ),
      ],
    );
  }
}

class GoalCard extends StatelessWidget {
  final Goal goal;
  const GoalCard({super.key, required this.goal});

  Future<void> _toggle(BuildContext c, AppStore s, bool done) async {
    if (done) {
      final ok = await confirm(c, 'Ångra slutförandet?',
          'Mynt och XP för målet dras tillbaka.', 'Ja, ångra');
      if (!ok || !c.mounted) return;
      final r = s.undo(goal);
      if (!r.ok) toast(c, r.error!);
      return;
    }
    final r = s.complete(goal);
    if (!r.ok) {
      toast(c, r.error!);
      return;
    }
    toast(
        c,
        '+${r.coins} MYNT – Bra jobbat! Du är ett steg närmare din nästa belöning.'
        '${r.bonus > 0 ? '  🔥 +${r.bonus} bonusmynt (7 i rad)!' : ''}');
    if (r.levelUp) {
      await celebrate(c, 'LEVEL UP!', 'Du har nått nivå ${r.level}.', Icons.emoji_events);
    } else if (r.allDone && c.mounted) {
      await celebrate(c, 'Du klarade det!', 'Alla dagens mål är slutförda. Bra jobbat!',
          Icons.celebration);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final done = s.isDone(goal, s.now());
    final streak = s.streak(goal);
    final icon = goalIcons[goal.icon.clamp(0, goalIcons.length - 1)];

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        color: done ? context.greenBg : context.cardC,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(context.dark ? 0 : 16),
              blurRadius: 16,
              offset: const Offset(0, 4)),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 6, 14),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: done ? C.green.withAlpha(40) : context.lineC,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: done ? C.green : context.strongC),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Opacity(
              opacity: done ? 0.7 : 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(goal.title,
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600, color: context.textC)),
                  if (goal.desc.isNotEmpty)
                    Text(goal.desc, style: TextStyle(fontSize: 13, color: context.subC)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 12,
                    children: [
                      Text(done ? '+${goal.coins} mynt intjänade' : '+${goal.coins} mynt',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: context.goldText)),
                      if (streak > 0)
                        Text('🔥 $streak ${streak == 1 ? 'dag' : 'dagar'}',
                            style: TextStyle(fontSize: 13, color: context.subC)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          GestureDetector(
            onTap: () => _toggle(context, s, done),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? C.green : Colors.transparent,
                  border: Border.all(color: done ? C.green : context.subC, width: 2),
                ),
                child: done ? const Icon(Icons.check, color: Colors.white, size: 20) : null,
              ),
            ),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: context.subC),
            onSelected: (v) async {
              if (v == 'edit') {
                showGoalForm(context, edit: goal);
              } else if (v == 'delete') {
                final ok = await confirm(context, 'Ta bort målet?',
                    '"${goal.title}" tas bort. Tidigare transaktioner finns kvar.', 'Ta bort');
                if (ok) s.deleteGoal(goal);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Redigera mål')),
              PopupMenuItem(value: 'delete', child: Text('Ta bort mål')),
            ],
          ),
        ],
      ),
    );
  }
}

// ======================= bank_page =======================


class BankPage extends StatelessWidget {
  const BankPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final recent = s.txs.reversed.take(5).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Text('Min Bank',
            style: TextStyle(
                fontSize: 32, fontWeight: FontWeight.w700, color: context.strongC)),
        const SizedBox(height: 4),
        Text('Din motivation växer för varje mål du klarar.',
            style: TextStyle(color: context.subC)),
        const SizedBox(height: 18),

        // Saldokort
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(color: C.navy, borderRadius: BorderRadius.circular(24)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('TOTALT SALDO',
                  style: TextStyle(
                      color: Colors.white60,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1)),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const CoinIcon(size: 38),
                  const SizedBox(width: 10),
                  AnimatedCount(s.balance,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 38, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 8),
                  const Text('MYNT',
                      style: TextStyle(
                          color: Colors.white70, fontSize: 16, fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: _MiniBox(label: 'Tjänat totalt', value: s.earned)),
                  const SizedBox(width: 12),
                  Expanded(child: _MiniBox(label: 'Spenderat totalt', value: s.spent)),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white24, height: 1),
              const SizedBox(height: 14),
              Text('${s.xp} XP · Nivå ${s.level}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: s.xpInLevel / 100,
                  minHeight: 6,
                  backgroundColor: Colors.white24,
                  valueColor: const AlwaysStoppedAnimation(C.green),
                ),
              ),
              const SizedBox(height: 6),
              Text('${100 - s.xpInLevel} XP till nivå ${s.level + 1}',
                  style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ],
          ),
        ),

        const SectionTitle('Belöningsskåp'),
        if (s.rewards.isEmpty)
          const EmptyState(
            icon: Icons.card_giftcard,
            title: 'Inga belöningar än',
            text: 'Skapa något roligt att se fram emot.',
          )
        else
          LayoutBuilder(builder: (c, box) {
            final cols = box.maxWidth >= 640 ? 3 : 2;
            final w = (box.maxWidth - 12 * (cols - 1)) / cols;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final r in s.rewards) SizedBox(width: w, child: RewardCard(reward: r)),
              ],
            );
          }),
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Skapa belöning',
          icon: Icons.add,
          onPressed: () => showRewardForm(context),
        ),

        SectionTitle(
          'Senaste aktivitet',
          trailing: s.txs.length > 5
              ? TextButton(
                  onPressed: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const HistoryPage())),
                  child: const Text('Visa alla'),
                )
              : null,
        ),
        if (recent.isEmpty)
          const EmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'Din resa börjar här',
            text: 'Slutför ett mål så dyker din första transaktion upp.',
          )
        else
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(children: [for (final t in recent) TxTile(t)]),
          ),
      ],
    );
  }
}

class _MiniBox extends StatelessWidget {
  final String label;
  final int value;
  const _MiniBox({required this.label, required this.value});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(20),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
          const SizedBox(height: 2),
          Text('$value mynt',
              style: const TextStyle(
                  color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class RewardCard extends StatelessWidget {
  final Reward reward;
  const RewardCard({super.key, required this.reward});

  Future<void> _redeem(BuildContext c, AppStore s) async {
    final ok = await confirm(
      c,
      'Vill du lösa in den här belöningen?',
      '"${reward.title}"\n${reward.cost} mynt kommer att dras från ditt saldo.',
      'Ja, lös in',
    );
    if (!ok || !c.mounted) return;
    final res = s.redeem(reward);
    if (!res.ok) {
      toast(c, res.error!);
      return;
    }
    await celebrate(c, 'Belöning inlöst!', 'Nu är det dags att njuta av din belöning.',
        rewardIcons[reward.icon.clamp(0, rewardIcons.length - 1)]);
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final can = s.balance >= reward.cost;
    final missing = reward.cost - s.balance;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: context.goldBg, shape: BoxShape.circle),
                child: Icon(rewardIcons[reward.icon.clamp(0, rewardIcons.length - 1)],
                    color: C.gold),
              ),
              const Spacer(),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: context.subC),
                onSelected: (v) async {
                  if (v == 'edit') {
                    showRewardForm(context, edit: reward);
                  } else if (v == 'delete') {
                    final ok = await confirm(context, 'Ta bort belöningen?',
                        '"${reward.title}" tas bort från ditt skåp.', 'Ta bort');
                    if (ok) s.deleteReward(reward);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Redigera')),
                  PopupMenuItem(value: 'delete', child: Text('Ta bort')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(reward.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600, color: context.textC)),
                if (reward.desc.isNotEmpty)
                  Text(reward.desc,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: context.subC)),
                const SizedBox(height: 6),
                Row(children: [
                  const CoinIcon(size: 16),
                  const SizedBox(width: 4),
                  Text('${reward.cost} mynt',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: context.goldText)),
                ]),
                if (reward.count > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text('Inlöst ${reward.count} ${reward.count == 1 ? 'gång' : 'gånger'}',
                        style: TextStyle(fontSize: 11, color: context.subC)),
                  ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: can ? () => _redeem(context, s) : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: C.navy,
                      foregroundColor: Colors.white,
                      shape:
                          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Lös in'),
                  ),
                ),
                if (!can)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Du saknar $missing mynt.',
                        style: TextStyle(fontSize: 12, color: context.goldText)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final all = s.txs.reversed.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Alla transaktioner')),
      body: all.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: EmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'Inga transaktioner än',
                text: 'Här visas allt du tjänar och spenderar.',
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              itemCount: all.length,
              separatorBuilder: (_, __) => Divider(height: 1, color: context.lineC),
              itemBuilder: (_, i) => TxTile(all[i]),
            ),
    );
  }
}

// ======================= stats_page =======================


class StatsPage extends StatefulWidget {
  const StatsPage({super.key});
  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  bool _week = true;
  int? _sel;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final days = _week ? s.weekDays() : s.monthDays();
    final counts = days.map(s.completedOn).toList();
    final coins = days.map(s.earnedOn).toList();
    final totalDone = counts.fold<int>(0, (a, b) => a + b);
    final totalCoins = coins.fold<int>(0, (a, b) => a + b);

    // Föregående period lika lång, för jämförelse i sammanfattningen.
    final prevDone = days
        .map((d) => DateTime(d.year, d.month, d.day - days.length))
        .map(s.completedOn)
        .fold<int>(0, (a, b) => a + b);

    final labels = [
      for (var i = 0; i < days.length; i++)
        _week
            ? weekdayLetters[i]
            : ((i % 5 == 0 || i == days.length - 1) ? '${days[i].day}' : ''),
    ];

    final sel = (_sel != null && _sel! < days.length) ? _sel : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Text('Dina framsteg',
            style: TextStyle(
                fontSize: 32, fontWeight: FontWeight.w700, color: context.strongC)),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: C.green,
              selectedForegroundColor: Colors.white,
            ),
            segments: const [
              ButtonSegment(value: true, label: Text('VECKA')),
              ButtonSegment(value: false, label: Text('MÅNAD')),
            ],
            selected: {_week},
            onSelectionChanged: (v) => setState(() {
              _week = v.first;
              _sel = null;
            }),
          ),
        ),
        const SizedBox(height: 16),
        if (s.completions.isEmpty)
          const EmptyState(
            icon: Icons.insights,
            title: 'Din resa börjar här',
            text: 'Slutför ditt första mål för att börja samla statistik.',
          )
        else ...[
          LayoutBuilder(builder: (c, box) {
            final w = (box.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                    width: w,
                    child: _Tile(
                        icon: Icons.check_circle_outline,
                        color: C.green,
                        value: '$totalDone',
                        label: 'Slutförda mål')),
                SizedBox(
                    width: w,
                    child: _Tile(
                        icon: Icons.monetization_on_outlined,
                        color: C.gold,
                        value: '$totalCoins',
                        label: 'Intjänade mynt')),
                SizedBox(
                    width: w,
                    child: _Tile(
                        icon: Icons.local_fire_department_outlined,
                        color: Colors.orange,
                        value: '${s.bestStreakOverall} dagar',
                        label: 'Bästa streak')),
                SizedBox(
                    width: w,
                    child: _Tile(
                        icon: Icons.bolt,
                        color: Colors.indigo,
                        value: '${s.xp} XP',
                        label: 'Din erfarenhet')),
              ],
            );
          }),
          const SizedBox(height: 16),
          _ChartCard(
            title: 'Dina slutförda mål',
            values: counts,
            labels: labels,
            color: C.green,
            selected: sel,
            onTap: (i) => setState(() => _sel = i),
          ),
          const SizedBox(height: 12),
          _ChartCard(
            title: 'Dina intjänade mynt',
            values: coins,
            labels: labels,
            color: C.gold,
            selected: sel,
            onTap: (i) => setState(() => _sel = i),
          ),
          if (sel != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: AppCard(
                color: context.greenBg,
                child: Text(
                  '${cap(weekdayNames[days[sel].weekday - 1])} ${days[sel].day} ${monthNames[days[sel].month - 1]}: '
                  '${counts[sel]} slutförda mål, ${coins[sel]} intjänade mynt.',
                  style: TextStyle(fontWeight: FontWeight.w600, color: context.textC),
                ),
              ),
            ),
          SectionTitle(_week ? 'Din vecka' : 'Din månad'),
          AppCard(
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Du slutförde $totalDone ${totalDone == 1 ? 'mål' : 'mål'} '
                    '${_week ? 'den här veckan' : 'den här månaden'}.',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600, color: context.textC),
                  ),
                  const SizedBox(height: 6),
                  Text('Du tjänade $totalCoins mynt.', style: TextStyle(color: context.textC)),
                  const SizedBox(height: 6),
                  Text(_message(totalDone, prevDone),
                      style: TextStyle(color: context.subC)),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  String _message(int now, int prev) {
    final p = _week ? 'veckan' : 'månaden';
    if (now == 0) {
      return 'Inget slutfört ännu den här perioden. Ett litet mål räcker för att komma igång.';
    }
    if (prev == 0) return 'Bra start på $p. Fortsätt i din egen takt!';
    if (now > prev) {
      return 'Det är ${now - prev} fler än föregående period. Fortsätt i din egen takt!';
    }
    if (now == prev) return 'Lika många som förra perioden – jämnt och fint!';
    return 'Lite lugnare än förra perioden, och det är helt okej. Vila hör också till.';
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value, label;
  const _Tile({required this.icon, required this.color, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
                color: color.withAlpha(40), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 12),
          Text(value,
              style: TextStyle(
                  fontSize: 24, fontWeight: FontWeight.w700, color: context.strongC)),
          Text(label, style: TextStyle(fontSize: 13, color: context.subC)),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final List<int> values;
  final List<String> labels;
  final Color color;
  final int? selected;
  final ValueChanged<int> onTap;
  const _ChartCard({
    required this.title,
    required this.values,
    required this.labels,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final mx = values.fold<int>(0, (a, b) => a > b ? a : b);
    final dense = values.length > 10;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w600, color: context.strongC)),
          const SizedBox(height: 16),
          SizedBox(
            height: 140,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < values.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onTap(i),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            margin: EdgeInsets.symmetric(horizontal: dense ? 1 : 6),
                            height: mx == 0 ? 4 : 4 + (values[i] / mx) * 100,
                            decoration: BoxDecoration(
                              color: i == selected
                                  ? context.strongC
                                  : color.withAlpha(values[i] == 0 ? 60 : 255),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            height: 14,
                            child: Text(labels[i],
                                maxLines: 1,
                                overflow: TextOverflow.visible,
                                softWrap: false,
                                style: TextStyle(
                                    fontSize: dense ? 9 : 11, color: context.subC)),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ======================= profile_page =======================


class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  Future<void> _editName(BuildContext c, AppStore s) async {
    final ctrl = TextEditingController(text: s.name);
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: const Text('Redigera profil'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Ditt namn'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Avbryt')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Spara')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) s.setName(ctrl.text);
    ctrl.dispose();
  }

  Future<void> _pickTheme(BuildContext c, AppStore s) async {
    final options = {
      ThemeMode.light: 'Ljust läge',
      ThemeMode.dark: 'Mörkt läge',
      ThemeMode.system: 'Följ telefonens inställning',
    };
    await showDialog<void>(
      context: c,
      builder: (d) => SimpleDialog(
        title: const Text('Tema'),
        children: [
          for (final e in options.entries)
            SimpleDialogOption(
              onPressed: () {
                s.setTheme(e.key);
                Navigator.pop(d);
              },
              child: Row(
                children: [
                  Expanded(child: Text(e.value)),
                  if (s.themeMode == e.key) const Icon(Icons.check, color: C.green),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
      children: [
        Center(child: Avatar(name: s.name, size: 96)),
        const SizedBox(height: 14),
        Center(
          child: Text(s.name,
              style: TextStyle(
                  fontSize: 26, fontWeight: FontWeight.w700, color: context.strongC)),
        ),
        const SizedBox(height: 4),
        Center(
          child: Text('Nivå ${s.level} · ${s.xp} XP', style: TextStyle(color: context.subC)),
        ),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: s.xpInLevel / 100,
            minHeight: 8,
            backgroundColor: context.lineC,
            valueColor: const AlwaysStoppedAnimation(C.green),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text('${100 - s.xpInLevel} XP till nivå ${s.level + 1}',
              style: TextStyle(fontSize: 12, color: context.subC)),
        ),
        const SizedBox(height: 10),
        Center(
          child: Text('Totalt intjänade mynt: ${s.earned}',
              style: TextStyle(fontWeight: FontWeight.w600, color: context.goldText)),
        ),
        const SizedBox(height: 24),
        SettingsGroup(title: 'KONTO', rows: [
          SettingRow(
              icon: Icons.person_outline,
              label: 'Redigera profil',
              onTap: () => _editName(context, s)),
        ]),
        const SizedBox(height: 20),
        SettingsGroup(title: 'APPINSTÄLLNINGAR', rows: [
          SettingRow(
              icon: Icons.palette_outlined,
              label: 'Tema',
              onTap: () => _pickTheme(context, s)),
          SettingRow(
            icon: Icons.auto_awesome_outlined,
            label: 'Animationer',
            trailing: Switch(value: s.animations, onChanged: s.setAnimations),
            onTap: () => s.setAnimations(!s.animations),
          ),
        ]),
        const SizedBox(height: 20),
        SettingsGroup(title: 'INTEGRITET', rows: [
          SettingRow(
            icon: Icons.privacy_tip_outlined,
            label: 'Vilka uppgifter sparas?',
            onTap: () => showDialog<void>(
              context: context,
              builder: (d) => AlertDialog(
                title: const Text('Dina uppgifter'),
                content: const Text(
                    'FlowBank sparar bara ditt namn, dina mål, belöningar och '
                    'transaktioner. Allt ligger lokalt på din enhet och skickas ingenstans. '
                    'Inga platsdata eller kontaktuppgifter samlas in.'),
                actions: [
                  FilledButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))
                ],
              ),
            ),
          ),
          SettingRow(
            icon: Icons.ios_share,
            label: 'Exportera mina uppgifter',
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: s.exportJson()));
              if (context.mounted) toast(context, 'Dina uppgifter kopierades till urklipp.');
            },
          ),
          SettingRow(
            icon: Icons.delete_outline,
            label: 'Radera mina uppgifter',
            onTap: () async {
              final ok = await confirm(
                context,
                'Radera alla uppgifter?',
                'Alla mål, belöningar, mynt och statistik raderas permanent. '
                    'Det går inte att ångra.',
                'Ja, radera allt',
              );
              if (ok) await s.resetAll();
            },
          ),
        ]),
      ],
    );
  }
}

class SettingsGroup extends StatelessWidget {
  final String title;
  final List<Widget> rows;
  const SettingsGroup({super.key, required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(title,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                  color: context.subC)),
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) Divider(height: 1, color: context.lineC),
                rows[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class SettingRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Widget? trailing;
  const SettingRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: context.strongC),
      title: Text(label, style: TextStyle(color: context.textC)),
      trailing: trailing ?? Icon(Icons.chevron_right, color: context.subC),
      onTap: onTap,
    );
  }
}

// ======================= onboarding =======================


class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key});
  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  static const _steps = 5;
  int _step = 0;

  final _name = TextEditingController();
  String? _nameErr;

  final _rName = TextEditingController();
  int _rCost = 20, _rIcon = 0;
  String? _rErr;

  static const _exampleGoals = [
    ('Plugga i 20 minuter', 3),
    ('Läsa i 15 minuter', 0),
    ('Städa i 10 minuter', 1),
  ];
  static const _exampleRewards = [
    ('Spela i 30 minuter', 20, 0),
    ('Se en film', 30, 1),
    ('Ta en extra paus', 15, 2),
  ];

  @override
  void dispose() {
    _name.dispose();
    _rName.dispose();
    super.dispose();
  }

  void _next() => setState(() => _step++);

  void _nameNext() {
    if (_name.text.trim().isEmpty) {
      setState(() => _nameErr = 'Skriv ditt namn för att gå vidare.');
      return;
    }
    _next();
  }

  void _finish(AppStore s) {
    final t = _rName.text.trim();
    if (t.isEmpty) {
      setState(() => _rErr = 'Skriv ett namn på belöningen.');
      return;
    }
    s.saveReward(Reward(
      id: s.newId(),
      title: t,
      icon: _rIcon,
      cost: _rCost,
      category: 'Egna belöningar',
      createdAt: s.now(),
    ));
    s.finishOnboarding(_name.text);
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              24, 16, 24, 16 + MediaQuery.of(context).viewInsets.bottom * 0),
          child: Column(
            children: [
              Row(
                children: [
                  if (_step > 0)
                    IconButton(
                      onPressed: () => setState(() => _step--),
                      icon: const Icon(Icons.arrow_back),
                    )
                  else
                    const SizedBox(width: 48, height: 48),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < _steps; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: i == _step ? 24 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i <= _step ? C.green : context.lineC,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(top: 16),
                      child: _page(context, s),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _title(BuildContext c, String t) => Text(t,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: c.strongC));

  Widget _sub(BuildContext c, String t) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(t,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: c.subC, height: 1.4)),
      );

  Widget _page(BuildContext context, AppStore s) {
    switch (_step) {
      case 0:
        return Column(
          children: [
            const SizedBox(height: 40),
            const FlowLogo(size: 110),
            const SizedBox(height: 14),
            Text('FLOWBANK',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                    color: context.strongC)),
            const SizedBox(height: 40),
            _title(context, 'Dina mål. Din bank. Ditt liv.'),
            _sub(context,
                'Samla mynt genom att göra saker som tar dig framåt. Använd dem till belöningar du själv väljer.'),
            const SizedBox(height: 48),
            PrimaryButton(label: 'Kom igång', onPressed: _next),
          ],
        );
      case 1:
        return Column(
          children: [
            _title(context, 'Så fungerar FlowBank'),
            const SizedBox(height: 24),
            _infoCard(context, Icons.flag_outlined, C.green, 'Sätt dina mål',
                'Bestäm vad du vill få gjort idag.'),
            _infoCard(context, Icons.monetization_on_outlined, C.gold, 'Tjäna mynt',
                'Varje avklarat mål ger dig mynt och XP.'),
            _infoCard(context, Icons.card_giftcard, Colors.indigo, 'Köp belöningar',
                'Använd dina mynt till saker du tycker om.'),
            const SizedBox(height: 16),
            PrimaryButton(label: 'Nästa', onPressed: _next),
          ],
        );
      case 2:
        return Column(
          children: [
            _title(context, 'Vad ska vi kalla dig?'),
            _sub(context,
                'Namnet sparas bara på din telefon. Ingen e-post eller annan information behövs.'),
            const SizedBox(height: 28),
            TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(fontSize: 18),
              decoration: InputDecoration(hintText: 'Ditt namn', errorText: _nameErr),
              onChanged: (_) {
                if (_nameErr != null) setState(() => _nameErr = null);
              },
              onSubmitted: (_) => _nameNext(),
            ),
            const SizedBox(height: 24),
            PrimaryButton(label: 'Fortsätt', onPressed: _nameNext),
          ],
        );
      case 3:
        final count = s.goals.length;
        return Column(
          children: [
            _title(context, 'Skapa dina första mål'),
            _sub(context, 'Lägg till 1–5 dagliga mål. Du kan ändra allt senare.'),
            const SizedBox(height: 20),
            for (final e in _exampleGoals)
              Builder(builder: (c) {
                final added = s.goals.any((g) => g.title == e.$1);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                    child: Row(
                      children: [
                        Icon(goalIcons[e.$2], color: C.green),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(e.$1,
                              style: TextStyle(
                                  fontWeight: FontWeight.w600, color: context.textC)),
                        ),
                        added
                            ? const Padding(
                                padding: EdgeInsets.all(10),
                                child: Icon(Icons.check_circle, color: C.green),
                              )
                            : FilledButton.tonal(
                                onPressed: count >= 5
                                    ? null
                                    : () => s.saveGoal(Goal(
                                          id: s.newId(),
                                          title: e.$1,
                                          icon: e.$2,
                                          createdAt: s.now(),
                                        )),
                                child: const Text('Lägg till'),
                              ),
                      ],
                    ),
                  ),
                );
              }),
            for (final g in s.goals.where((g) => !_exampleGoals.any((e) => e.$1 == g.title)))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Row(
                    children: [
                      Icon(goalIcons[g.icon.clamp(0, goalIcons.length - 1)], color: C.green),
                      const SizedBox(width: 12),
                      Expanded(child: Text(g.title)),
                      const Icon(Icons.check_circle, color: C.green),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: count >= 5 ? null : () => showGoalForm(context),
              icon: const Icon(Icons.add),
              label: const Text('Skapa eget mål'),
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: count == 0 ? 'Lägg till minst ett mål' : 'Fortsätt',
              onPressed: count == 0 ? null : _next,
            ),
          ],
        );
      default:
        return Column(
          children: [
            _title(context, 'Skapa din första belöning'),
            _sub(context, 'Nu behöver du något roligt att se fram emot!'),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final e in _exampleRewards)
                  ActionChip(
                    avatar: Icon(rewardIcons[e.$3], size: 18),
                    label: Text(e.$1),
                    onPressed: () => setState(() {
                      _rName.text = e.$1;
                      _rCost = e.$2;
                      _rIcon = e.$3;
                      _rErr = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _rName,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                  hintText: 'Eller skriv en egen belöning', errorText: _rErr),
              onChanged: (_) {
                if (_rErr != null) setState(() => _rErr = null);
              },
            ),
            const SizedBox(height: 14),
            CoinStepper(value: _rCost, onChanged: (v) => setState(() => _rCost = v)),
            const SizedBox(height: 24),
            PrimaryButton(label: 'Skapa min belöning', onPressed: () => _finish(s)),
          ],
        );
    }
  }

  Widget _infoCard(BuildContext c, IconData icon, Color color, String title, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                  color: color.withAlpha(40), borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w600, color: c.strongC)),
                  const SizedBox(height: 2),
                  Text(text, style: TextStyle(color: c.subC)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================= main =======================


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore();
  await store.load();
  runApp(FlowBankApp(store: store));
}

class FlowBankApp extends StatelessWidget {
  final AppStore store;
  const FlowBankApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return StoreScope(
      store: store,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => MaterialApp(
          title: 'FlowBank',
          debugShowCheckedModeBanner: false,
          themeMode: store.themeMode,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          home: !store.loaded
              ? const Scaffold(body: Center(child: CircularProgressIndicator()))
              : (store.onboarded ? const Shell() : const OnboardingFlow()),
        ),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      TodayPage(openBank: () => setState(() => _tab = 1)),
      const BankPage(),
      const StatsPage(),
      const ProfilePage(),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: KeyedSubtree(key: ValueKey(_tab), child: pages[_tab]),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home, color: C.green),
              label: 'Idag'),
          NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet, color: C.green),
              label: 'Bank'),
          NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart, color: C.green),
              label: 'Statistik'),
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person, color: C.green),
              label: 'Profil'),
        ],
      ),
    );
  }
}

