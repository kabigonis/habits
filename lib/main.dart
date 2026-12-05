import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const palette = [Color(0xFF2E7DD7), Color(0xFFD6336C), Color(0xFFF08C00), Color(0xFF7048E8), Color(0xFF2F9E44), Color(0xFF0CA6A6), Color(0xFFE8590C), Color(0xFF868E96)];
const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String dk(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime dayOf(DateTime d, [int offset = 0]) => DateTime(d.year, d.month, d.day + offset);

class Habit {
  String id, name, question;
  int color, perWeek;
  Set<String> checks;
  Habit({required this.id, required this.name, required this.question, required this.color, required this.perWeek, Set<String>? checks}) : checks = checks ?? {};

  List<double> scoreSeries(int n) {
    if (checks.isEmpty) return List.filled(n, 0.0);
    final today = dayOf(DateTime.now());
    final first = checks.map(DateTime.parse).reduce((a, b) => a.isBefore(b) ? a : b);
    final m = pow(0.5, sqrt(perWeek / 7) / 13).toDouble();
    double s = 0;
    final all = <double>[];
    for (var d = first; !d.isAfter(today); d = dayOf(d, 1)) {
      s = s * m + (checks.contains(dk(d)) ? 1.0 : 0.0) * (1 - m);
      all.add(s);
    }
    if (all.length >= n) return all.sublist(all.length - n);
    return [...List.filled(n - all.length, 0.0), ...all];
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'question': question, 'color': color, 'perWeek': perWeek, 'checks': checks.toList()};
  factory Habit.fromJson(Map<String, dynamic> j) => Habit(id: j['id'], name: j['name'], question: j['question'], color: j['color'], perWeek: j['perWeek'], checks: Set<String>.from(j['checks']));
}

class Store extends ChangeNotifier {
  List<Habit> habits = [];
  SharedPreferences? prefs;

  Future<void> load() async {
    prefs = await SharedPreferences.getInstance();
    final raw = prefs!.getString('habits');
    if (raw != null) habits = (jsonDecode(raw) as List).map((e) => Habit.fromJson(e)).toList();
    notifyListeners();
  }

  void _commit() {
    prefs?.setString('habits', jsonEncode(habits.map((h) => h.toJson()).toList()));
    notifyListeners();
  }

  void toggle(Habit h, DateTime d) {
    final k = dk(d);
    if (!h.checks.remove(k)) h.checks.add(k);
    _commit();
  }

  void add(Habit h) {
    habits.add(h);
    _commit();
  }

  void remove(Habit h) {
    habits.remove(h);
    _commit();
  }
}

final store = Store();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  store.load();
  runApp(const HabitsApp());
}

class HabitsApp extends StatelessWidget {
  const HabitsApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Habits',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.system,
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: palette[0]),
        darkTheme: ThemeData(useMaterial3: true, brightness: Brightness.dark, colorSchemeSeed: palette[0]),
        home: const Home(),
      );
}

class Home extends StatelessWidget {
  const Home({super.key});

  Future<void> _add(BuildContext context) async {
    final h = await showDialog<Habit>(context: context, builder: (_) => const AddDialog());
    if (h != null) store.add(h);
  }

  @override
  Widget build(BuildContext context) {
    final today = dayOf(DateTime.now());
    final days = [for (int i = 0; i < 5; i++) dayOf(today, -i)];
    return Scaffold(
      appBar: AppBar(title: const Text('Habits'), actions: [IconButton(icon: const Icon(Icons.add), onPressed: () => _add(context))]),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
            child: Row(children: [
              const Spacer(),
              for (final d in days)
                SizedBox(width: 48, child: Text('${dayNames[d.weekday - 1]}\n${d.day}', textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall)),
            ]),
          ),
          if (store.habits.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No habits yet. Tap + to add one.'))),
          for (final h in store.habits)
            InkWell(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Detail(habit: h))),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                child: Row(children: [
                  Expanded(child: Text(h.name, style: TextStyle(fontSize: 16, color: Color(h.color)))),
                  for (final d in days)
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: IconButton(
                        onPressed: () => store.toggle(h, d),
                        icon: h.checks.contains(dk(d)) ? Icon(Icons.check, color: Color(h.color)) : const Icon(Icons.close, color: Colors.grey, size: 18),
                      ),
                    ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

class Detail extends StatelessWidget {
  final Habit habit;
  const Detail({super.key, required this.habit});

  @override
  Widget build(BuildContext context) {
    final c = Color(habit.color);
    final now = DateTime.now();
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final s = habit.scoreSeries(366);
        String pct(double v) => '${(v * 100).round()}%';
        String diff(double v) => '${v >= 0 ? '+' : ''}${(v * 100).round()}%';
        final months = [for (int i = 11; i >= 0; i--) DateTime(now.year, now.month - i)];
        final counts = [for (final m in months) habit.checks.where((k) => k.startsWith('${m.year}-${m.month.toString().padLeft(2, '0')}')).length];
        return Scaffold(
          appBar: AppBar(
            backgroundColor: c,
            foregroundColor: Colors.white,
            title: Text(habit.name),
            actions: [
              IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  Navigator.pop(context);
                  store.remove(habit);
                },
              ),
            ],
          ),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Text(habit.question, style: TextStyle(fontSize: 16, color: c)),
            const SizedBox(height: 16),
            _title('Overview', c),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              _stat(pct(s.last), 'Score', c),
              _stat(diff(s.last - s[335]), 'Month', c),
              _stat(diff(s.last - s[0]), 'Year', c),
              _stat('${habit.checks.length}', 'Total', c),
            ]),
            const SizedBox(height: 24),
            _title('Score', c),
            SizedBox(height: 160, child: CustomPaint(painter: LinePainter(s.sublist(276), c), size: Size.infinite)),
            const SizedBox(height: 24),
            _title('History', c),
            SizedBox(height: 140, child: CustomPaint(painter: BarPainter(counts, c), size: Size.infinite)),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(_mon(months.first)), Text(_mon(months.last))]),
            const SizedBox(height: 24),
            _title('Calendar', c),
            _calendar(c),
          ]),
        );
      },
    );
  }

  String _mon(DateTime d) => const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1];

  Widget _title(String t, Color c) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: TextStyle(fontSize: 18, color: c)));

  Widget _stat(String v, String l, Color c) => Column(children: [Text(v, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: c)), Text(l, style: const TextStyle(color: Colors.grey))]);

  Widget _calendar(Color c) {
    final today = dayOf(DateTime.now());
    final start = dayOf(today, -(today.weekday - 1) - 98);
    final cols = <Widget>[];
    for (int w = 0; w < 15; w++) {
      final cells = <Widget>[];
      for (int d = 0; d < 7; d++) {
        final day = dayOf(start, w * 7 + d);
        final future = day.isAfter(today);
        final on = habit.checks.contains(dk(day));
        cells.add(Container(
          width: 20,
          height: 20,
          margin: const EdgeInsets.all(2),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: future ? Colors.transparent : (on ? c : Colors.grey.withOpacity(.25)), borderRadius: BorderRadius.circular(4)),
          child: future ? null : Text('${day.day}', style: TextStyle(fontSize: 8, color: on ? Colors.white : Colors.grey)),
        ));
      }
      cols.add(Column(children: cells));
    }
    return SingleChildScrollView(scrollDirection: Axis.horizontal, reverse: true, child: Row(children: cols));
  }
}

class LinePainter extends CustomPainter {
  final List<double> v;
  final Color color;
  LinePainter(this.v, this.color);
  @override
  void paint(Canvas canvas, Size s) {
    final grid = Paint()..color = Colors.grey.withOpacity(.3)..strokeWidth = 1;
    for (int i = 0; i <= 4; i++) {
      final y = s.height * (1 - i / 4);
      canvas.drawLine(Offset(0, y), Offset(s.width, y), grid);
    }
    final p = Path();
    for (int i = 0; i < v.length; i++) {
      final pt = Offset(s.width * i / (v.length - 1), s.height * (1 - v[i]));
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(p, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2.5..strokeJoin = StrokeJoin.round);
  }
  @override
  bool shouldRepaint(LinePainter o) => true;
}

class BarPainter extends CustomPainter {
  final List<int> v;
  final Color color;
  BarPainter(this.v, this.color);
  @override
  void paint(Canvas canvas, Size s) {
    final top = max(1, v.reduce(max));
    final w = s.width / v.length;
    for (int i = 0; i < v.length; i++) {
      final h = s.height * v[i] / top;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(i * w + w * .15, s.height - h, w * .7, h), const Radius.circular(3)), Paint()..color = color);
    }
  }
  @override
  bool shouldRepaint(BarPainter o) => true;
}

class AddDialog extends StatefulWidget {
  const AddDialog({super.key});
  @override
  State<AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<AddDialog> {
  final name = TextEditingController();
  final question = TextEditingController();
  int color = 0, perWeek = 7;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('New habit'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Name', hintText: 'e.g. Meditate')),
            TextField(controller: question, decoration: const InputDecoration(labelText: 'Question', hintText: 'e.g. Did you meditate today?')),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (int i = 0; i < palette.length; i++)
                GestureDetector(onTap: () => setState(() => color = i), child: CircleAvatar(radius: 16, backgroundColor: palette[i], child: color == i ? const Icon(Icons.check, size: 18, color: Colors.white) : null)),
            ]),
            const SizedBox(height: 12),
            DropdownButton<int>(
              value: perWeek,
              isExpanded: true,
              items: [for (int i = 1; i <= 7; i++) DropdownMenuItem(value: i, child: Text(i == 7 ? 'Every day' : '$i times per week'))],
              onChanged: (v) => setState(() => perWeek = v!),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isEmpty) return;
              Navigator.pop(context, Habit(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name.text.trim(), question: question.text.trim().isEmpty ? 'Did you do it today?' : question.text.trim(), color: palette[color].value, perWeek: perWeek));
            },
            child: const Text('Save'),
          ),
        ],
      );
}
