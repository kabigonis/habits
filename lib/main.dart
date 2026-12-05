import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const palette = [Color(0xFF2E7DD7), Color(0xFFD6336C), Color(0xFFF08C00), Color(0xFF7048E8), Color(0xFF2F9E44), Color(0xFF0CA6A6), Color(0xFFE8590C), Color(0xFF868E96), Color(0xFFE03131), Color(0xFFAE3EC9), Color(0xFF4263EB), Color(0xFF1098AD), Color(0xFF74B816), Color(0xFFF59F00), Color(0xFF846358), Color(0xFFFF8787)];
String fmt(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();
const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String dk(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime dayOf(DateTime d, [int offset = 0]) => DateTime(d.year, d.month, d.day + offset);

class Habit {
  String id, name, question, unit;
  int color, perWeek;
  bool measurable;
  double target;
  Set<String> checks;
  Map<String, double> values;
  Habit({required this.id, required this.name, required this.question, required this.color, required this.perWeek, this.measurable = false, this.unit = '', this.target = 1, Set<String>? checks, Map<String, double>? values})
      : checks = checks ?? {},
        values = values ?? {};

  bool done(String k) => measurable ? (values[k] ?? 0) >= target : checks.contains(k);
  Iterable<String> get doneKeys => measurable ? values.entries.where((e) => e.value >= target).map((e) => e.key) : checks;

  List<double> scoreSeries(int n) {
    final keys = doneKeys.toList();
    if (keys.isEmpty) return List.filled(n, 0.0);
    final today = dayOf(DateTime.now());
    final first = keys.map(DateTime.parse).reduce((a, b) => a.isBefore(b) ? a : b);
    final m = pow(0.5, sqrt(perWeek / 7) / 13).toDouble();
    double s = 0;
    final all = <double>[];
    for (var d = first; !d.isAfter(today); d = dayOf(d, 1)) {
      s = s * m + (done(dk(d)) ? 1.0 : 0.0) * (1 - m);
      all.add(s);
    }
    if (all.length >= n) return all.sublist(all.length - n);
    return [...List.filled(n - all.length, 0.0), ...all];
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'question': question, 'color': color, 'perWeek': perWeek, 'measurable': measurable, 'unit': unit, 'target': target, 'checks': checks.toList(), 'values': values};
  factory Habit.fromJson(Map<String, dynamic> j) => Habit(
        id: j['id'], name: j['name'], question: j['question'], color: j['color'], perWeek: j['perWeek'],
        measurable: j['measurable'] ?? false, unit: j['unit'] ?? '', target: ((j['target'] ?? 1) as num).toDouble(),
        checks: Set<String>.from(j['checks'] ?? []),
        values: {for (final e in ((j['values'] ?? {}) as Map).entries) e.key as String: (e.value as num).toDouble()});
}

class Store extends ChangeNotifier {
  List<Habit> habits = [];
  SharedPreferences? prefs;
  bool pureBlack = false;

  Future<void> load() async {
    prefs = await SharedPreferences.getInstance();
    pureBlack = prefs!.getBool('pureBlack') ?? false;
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

  void setPureBlack(bool v) {
    pureBlack = v;
    prefs?.setBool('pureBlack', v);
    notifyListeners();
  }

  void setValue(Habit h, DateTime d, double v) {
    h.values[dk(d)] = v;
    _commit();
  }

  void update(Habit o, Habit n) {
    o.name = n.name;
    o.question = n.question;
    o.color = n.color;
    o.perWeek = n.perWeek;
    o.unit = n.unit;
    o.target = n.target;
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
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => MaterialApp(
          title: 'Habits',
          debugShowCheckedModeBanner: false,
          themeMode: ThemeMode.system,
          theme: ThemeData(useMaterial3: true, colorSchemeSeed: palette[0]),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorSchemeSeed: palette[0],
            scaffoldBackgroundColor: store.pureBlack ? Colors.black : null,
            appBarTheme: AppBarTheme(backgroundColor: store.pureBlack ? Colors.black : null),
          ),
          home: const Home(),
        ),
      );
}

class Home extends StatelessWidget {
  const Home({super.key});

  Future<void> _add(BuildContext context) async {
    final type = await showDialog<bool>(
      context: context,
      builder: (ctx) => SimpleDialog(title: const Text('New habit'), children: [
        SimpleDialogOption(onPressed: () => Navigator.pop(ctx, false), child: const Text('Yes or No\ne.g. Did you wake up early today?')),
        SimpleDialogOption(onPressed: () => Navigator.pop(ctx, true), child: const Text('Measurable\ne.g. How many miles did you run today?')),
      ]),
    );
    if (type == null || !context.mounted) return;
    final h = await showDialog<Habit>(context: context, builder: (_) => AddDialog(measurable: type));
    if (h != null) store.add(h);
  }

  Future<double?> _askValue(BuildContext context, Habit h, double v) {
    final c = TextEditingController(text: fmt(v));
    return showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(h.name),
        content: TextField(controller: c, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(suffixText: h.unit)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text) ?? 0), child: const Text('Save')),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, Habit h, DateTime d) {
    final k = dk(d);
    final c = Color(h.color);
    if (!h.measurable) {
      return SizedBox(
        width: 48,
        height: 48,
        child: IconButton(
          onPressed: () => store.toggle(h, d),
          icon: h.done(k) ? Icon(Icons.check, color: c) : const Icon(Icons.close, color: Colors.grey, size: 18),
        ),
      );
    }
    final v = h.values[k] ?? 0;
    return InkWell(
      onTap: () async {
        final r = await _askValue(context, h, v);
        if (r != null) store.setValue(h, d, r);
      },
      child: SizedBox(
        width: 48,
        height: 48,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(fmt(v), style: TextStyle(fontWeight: FontWeight.w600, color: h.done(k) ? c : Colors.grey)),
          Text(h.unit, style: const TextStyle(fontSize: 9, color: Colors.grey), overflow: TextOverflow.ellipsis),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = dayOf(DateTime.now());
    return Scaffold(
      appBar: AppBar(title: const Text('Habits'), actions: [
        IconButton(icon: const Icon(Icons.add), onPressed: () => _add(context)),
        ListenableBuilder(
          listenable: store,
          builder: (context, _) => PopupMenuButton<int>(
            onSelected: (_) => store.setPureBlack(!store.pureBlack),
            itemBuilder: (_) => [PopupMenuItem(value: 1, child: Text(store.pureBlack ? 'Use grey dark theme' : 'Use pure black dark theme'))],
          ),
        ),
      ]),
      body: LayoutBuilder(builder: (context, box) {
        final nameW = min(box.maxWidth * .4, 220.0);
        final n = max(3, min(40, ((box.maxWidth - nameW - 24) / 48).floor()));
        final days = [for (int i = 0; i < n; i++) dayOf(today, -i)];
        return ListenableBuilder(
          listenable: store,
          builder: (context, _) => ListView(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
              child: Row(children: [
                SizedBox(width: nameW),
                for (final d in days) SizedBox(width: 48, child: Text('${dayNames[d.weekday - 1]}\n${d.day}', textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall)),
              ]),
            ),
            if (store.habits.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No habits yet. Tap + to add one.'))),
            for (final h in store.habits)
              InkWell(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Detail(habit: h))),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                  child: Row(children: [
                    SizedBox(width: nameW, child: Text(h.name, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, color: Color(h.color)))),
                    for (final d in days) _cell(context, h, d),
                  ]),
                ),
              ),
          ]),
        );
      }),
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
        final counts = [for (final m in months) habit.doneKeys.where((k) => k.startsWith('${m.year}-${m.month.toString().padLeft(2, '0')}')).length];
        return Scaffold(
          appBar: AppBar(
            backgroundColor: c,
            foregroundColor: Colors.white,
            title: Text(habit.name),
            actions: [
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                onPressed: () async {
                  final h = await showDialog<Habit>(context: context, builder: (_) => AddDialog(measurable: habit.measurable, habit: habit));
                  if (h != null) store.update(habit, h);
                },
              ),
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
              _stat('${habit.doneKeys.length}', 'Total', c),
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
        final on = habit.done(dk(day));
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
  final bool measurable;
  final Habit? habit;
  const AddDialog({super.key, required this.measurable, this.habit});
  @override
  State<AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<AddDialog> {
  late final name = TextEditingController(text: widget.habit?.name ?? '');
  late final question = TextEditingController(text: widget.habit?.question ?? '');
  late final unit = TextEditingController(text: widget.habit?.unit ?? '');
  late final target = TextEditingController(text: widget.habit == null ? '' : fmt(widget.habit!.target));
  late int color = widget.habit?.color ?? palette[0].value;
  late int perWeek = widget.habit?.perWeek ?? 7;

  Future<void> _pickColor() async {
    final c = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Wrap(spacing: 12, runSpacing: 12, children: [
          for (final p in palette) GestureDetector(onTap: () => Navigator.pop(ctx, p.value), child: CircleAvatar(radius: 20, backgroundColor: p, child: p.value == color ? const Icon(Icons.check, color: Colors.white) : null)),
        ]),
      ),
    );
    if (c != null) setState(() => color = c);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.habit == null ? 'New habit' : 'Edit habit'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(child: TextField(controller: name, autofocus: true, decoration: InputDecoration(labelText: 'Name', hintText: widget.measurable ? 'e.g. Run' : 'e.g. Meditate'))),
              const SizedBox(width: 12),
              GestureDetector(onTap: _pickColor, child: Container(width: 36, height: 36, decoration: BoxDecoration(color: Color(color), borderRadius: BorderRadius.circular(8)))),
            ]),
            TextField(controller: question, decoration: InputDecoration(labelText: 'Question', hintText: widget.measurable ? 'e.g. How many miles did you run today?' : 'e.g. Did you meditate today?')),
            if (widget.measurable) ...[
              Row(children: [
                Expanded(child: TextField(controller: unit, decoration: const InputDecoration(labelText: 'Unit', hintText: 'e.g. miles'))),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: target, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Target', hintText: 'e.g. 3'))),
              ]),
            ],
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
              Navigator.pop(
                context,
                Habit(
                  id: widget.habit?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
                  name: name.text.trim(),
                  question: question.text.trim().isEmpty ? 'Did you do it today?' : question.text.trim(),
                  color: color,
                  perWeek: perWeek,
                  measurable: widget.measurable,
                  unit: unit.text.trim(),
                  target: double.tryParse(target.text) ?? 1,
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      );
}
