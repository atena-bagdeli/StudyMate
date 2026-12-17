import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:shared_preferences/shared_preferences.dart';

const teal = Color(0xFF0A4D5E);
const pastels = [Color(0xFFF2CDEA), Color(0xFFD3CEF5), Color(0xFFC9E7F1), Color(0xFFD5F1CC), Color(0xFFF4F6A8)];
const ink = Color(0xFF17272C);

// ذخیره‌ی محلی (در مرحله‌ی ۲ با دیتابیس جایگزین می‌شود)
bool fa = true, dark = false;
List<Map<String, dynamic>> courses = [], tasks = [], sessions = [], notes = [];
String tr(String f, String e) => fa ? f : e;

Future<void> save() async {
  final p = await SharedPreferences.getInstance();
  await p.setString('studymate', jsonEncode({'fa': fa, 'dark': dark, 'courses': courses, 'tasks': tasks, 'sessions': sessions, 'notes': notes}));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final raw = (await SharedPreferences.getInstance()).getString('studymate');
  if (raw != null) {
    final d = jsonDecode(raw);
    fa = d['fa'];
    dark = d['dark'];
    courses = List<Map<String, dynamic>>.from(d['courses']);
    tasks = List<Map<String, dynamic>>.from(d['tasks']);
    sessions = List<Map<String, dynamic>>.from(d['sessions'] ?? []);
    notes = List<Map<String, dynamic>>.from(d['notes'] ?? []);
  }
  runApp(const App());
}

class App extends StatefulWidget {
  const App({super.key});
  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  int tab = 0;
  bool splash = true;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => splash = false);
    });
  }

  // (فارسی، انگلیسی، آیکون)
  static const pages = [
    ('خانه', 'Dashboard', Icons.home_outlined),
    ('درس‌ها', 'Courses', Icons.menu_book_outlined),
    ('تکالیف', 'Assignments', Icons.task_alt),
    ('امتحانات', 'Exams', Icons.school_outlined),
    ('تقویم', 'Calendar', Icons.calendar_month_outlined),
    ('جزوه‌ها', 'Notes', Icons.sticky_note_2_outlined),
    ('یادداشت صوتی', 'Voice Notes', Icons.mic_none),
    ('تایمر مطالعه', 'Study Timer', Icons.timer_outlined),
    ('آمار', 'Statistics', Icons.bar_chart),
    ('ترم‌ها', 'Semesters', Icons.layers_outlined),
    ('تنظیمات', 'Settings', Icons.settings_outlined),
  ];
  static const bar = [0, 1, 2, 3, 7];
  String pageName(int i) => tr(pages[i].$1, pages[i].$2);
  bool onlyOpen = true;

  void change(VoidCallback f) {
    setState(f);
    save();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: teal, brightness: dark ? Brightness.dark : Brightness.light),
        scaffoldBackgroundColor: dark ? const Color(0xFF101A1D) : const Color(0xFFEAF2F4),
      ),
      builder: (_, child) => Directionality(textDirection: fa ? TextDirection.rtl : TextDirection.ltr, child: child!),
      home: Builder(builder: (context) {
        if (splash) {
          return const Scaffold(
            backgroundColor: teal,
            body: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.auto_stories, size: 72, color: Color(0xFFF2CDEA)),
                SizedBox(height: 12),
                Text('StudyMate', style: TextStyle(fontSize: 30, color: Colors.white, fontWeight: FontWeight.bold)),
              ]),
            ),
          );
        }
        final wide = MediaQuery.sizeOf(context).width >= 800;
        final body = Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(key: ValueKey(tab), padding: const EdgeInsets.fromLTRB(18, 16, 18, 90), children: page(context)),
          ),
        );
        return Scaffold(
          body: SafeArea(
            child: wide ? Row(children: [sidebar(), Expanded(child: body)]) : body,
          ),
          floatingActionButton: tab == 1 || tab == 2 || tab == 5
              ? FloatingActionButton(
                  backgroundColor: teal,
                  foregroundColor: Colors.white,
                  onPressed: () => tab == 1
                      ? editCourse(context)
                      : tab == 2
                          ? editTask(context)
                          : openNote(context),
                  child: const Icon(Icons.add))
              : null,
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: bar.contains(tab) ? bar.indexOf(tab) : bar.length,
                  onDestinationSelected: (i) => setState(() => tab = i < bar.length ? bar[i] : 11),
                  destinations: [
                    for (final i in bar)
                      NavigationDestination(
                          icon: Icon(pages[i].$3), label: i == 7 ? tr('تایمر', 'Timer') : i == 0 ? tr('خانه', 'Home') : i == 2 ? tr('تکالیف', 'Tasks') : pageName(i)),
                    NavigationDestination(icon: const Icon(Icons.grid_view), label: tr('بیشتر', 'More')),
                  ],
                ),
        );
      }),
    );
  }

  Widget sidebar() => Container(
        width: 230,
        color: teal,
        child: ListView(padding: const EdgeInsets.all(12), children: [
          const Padding(
              padding: EdgeInsets.all(12),
              child: Text('StudyMate', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold))),
          for (var i = 0; i < pages.length; i++)
            Material(
              color: tab == i ? pastels[0] : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
              child: ListTile(
                dense: true,
                leading: Icon(pages[i].$3, color: tab == i ? ink : Colors.white),
                title: Text(pageName(i), style: TextStyle(color: tab == i ? ink : Colors.white)),
                onTap: () => setState(() => tab = i),
              ),
            ),
        ]),
      );

  List<Widget> page(BuildContext context) {
    if (tab == 0) return home(context);
    if (tab == 1) return courseList(context);
    if (tab == 2) return taskList(context);
    if (tab == 3) return examList(context);
    if (tab == 5) return noteList(context);
    if (tab == 7) return timerPage();
    if (tab == 10) {
      return [
        title(pageName(10)),
        card(SwitchListTile(
            title: Text(tr('تم تاریک', 'Dark mode')), value: dark, onChanged: (v) => change(() => dark = v))),
        card(SwitchListTile(title: const Text('English'), value: !fa, onChanged: (v) => change(() => fa = !v))),
        card(Text(tr('StudyMate، برنامه‌ریز تحصیلی آفلاین', 'StudyMate, an offline study planner')), color: pastels[1]),
      ];
    }
    if (tab == 11) {
      return [
        title(tr('بیشتر', 'More')),
        GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 12, childAspectRatio: 1.5, children: [
          for (var i = 0; i < pages.length; i++)
            if (!bar.contains(i))
            card(
              Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(pages[i].$3, size: 30),
                  const SizedBox(height: 6),
                  Text(pageName(i)),
                ]),
              ),
              color: pastels[i % pastels.length],
              onTap: () => setState(() => tab = i),
            ),
        ]),
      ];
    }
    return [
      title(pageName(tab)),
      card(
        SizedBox(
          height: 200,
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(pages[tab].$3, size: 56),
              const SizedBox(height: 10),
              Text(tr('این صفحه در مرحله‌ی بعد ساخته می‌شود 🌸', 'Coming in a later phase 🌸')),
            ]),
          ),
        ),
        color: pastels[tab % pastels.length],
      ),
    ];
  }

  Widget weekStrip() {
    final now = DateTime.now();
    final open = tasks.where((t) => t['done'] != true);
    final counts = [for (var i = 0; i < 7; i++) open.where((t) => daysLeft(t) == i).length];
    const short = ['د', 'س', 'چ', 'پ', 'ج', 'ش', 'ی'];
    const en = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];
    return card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr('هفته‌ی پیش رو', 'Week ahead'), style: const TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Column(children: [
              Container(
                width: 16,
                height: 14 + 14.0 * counts[i].clamp(0, 4),
                decoration: BoxDecoration(
                    color: counts[i] == 0 ? pastels[2] : pastels[1], borderRadius: BorderRadius.circular(8)),
              ),
              const SizedBox(height: 8),
              CircleAvatar(
                radius: 15,
                backgroundColor: i == 0 ? teal : Colors.transparent,
                child: Text((fa ? short : en)[(now.weekday - 1 + i) % 7],
                    style: TextStyle(fontSize: 12, color: i == 0 || dark ? Colors.white : ink)),
              ),
            ]),
          ),
      ]),
    ]));
  }

  Widget card(Widget child, {Color? color, VoidCallback? onTap}) {
    final c = color ?? (dark ? const Color(0xFF1C2A2F) : Colors.white);
    final text = color == null ? (dark ? Colors.white : ink) : (color == teal ? Colors.white : ink);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: c,
        borderRadius: BorderRadius.circular(26),
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: IconTheme(
              data: IconThemeData(color: text),
              child: DefaultTextStyle.merge(style: TextStyle(color: text), child: child),
            ),
          ),
        ),
      ),
    );
  }

  Widget title(String s) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Text(s, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)));

  Widget big(String label, IconData icon, Color color, VoidCallback onTap) => Expanded(
        child: card(
          SizedBox(
            height: 80,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 34),
              const Spacer(),
              Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
            ]),
          ),
          color: color,
          onTap: onTap,
        ),
      );

  String dateText(String iso) {
    final d = DateTime.parse(iso);
    if (!fa) return '${d.year}/${d.month}/${d.day}';
    final j = Jalali.fromDateTime(d).formatter;
    return '${j.d} ${j.mN}';
  }

  int daysLeft(Map t) {
    final d = DateTime.parse(t['due']), n = DateTime.now();
    return DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
  }

  String courseName(String? id) =>
      courses.where((c) => c['id'] == id).map((c) => c['name'] as String).firstOrNull ?? tr('بدون درس', 'No course');

  List<Map<String, dynamic>> get sortedTasks => [...tasks]..sort((a, b) => (a['due'] as String).compareTo(b['due']));

  Widget taskCard(BuildContext context, Map<String, dynamic> t) {
    final left = daysLeft(t), done = t['done'] == true;
    final when = done
        ? tr('انجام شد', 'Done')
        : left < 0
            ? tr('عقب‌افتاده', 'Overdue')
            : left == 0
                ? tr('امروز', 'Today')
                : tr('$left روز مانده', '$left days left');
    return card(
      Row(children: [
        IconButton(
            icon: Icon(done ? Icons.check_circle : Icons.circle_outlined),
            onPressed: () => change(() => t['done'] = !done)),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t['title'],
                style: TextStyle(fontWeight: FontWeight.bold, decoration: done ? TextDecoration.lineThrough : null)),
            Text('${courseName(t['course'])} · ${dateText(t['due'])} · $when', style: const TextStyle(fontSize: 12)),
          ]),
        ),
        if (t['high'] == true) const Icon(Icons.flag, color: Colors.pinkAccent),
        IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => change(() => tasks.remove(t))),
      ]),
      onTap: () => editTask(context, t),
    );
  }

  List<Widget> home(BuildContext context) {
    final open = sortedTasks.where((t) => t['done'] != true).toList();
    final today = courses.where((c) => (c['days'] as List).contains(DateTime.now().weekday)).toList();
    return [
      Row(children: [
        Expanded(
            child: Text(tr('سلام 👋\nامروز چی بخونیم؟', 'Hello 👋\nReady to study?'),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))),
        TextButton(onPressed: () => change(() => fa = !fa), child: Text(fa ? 'EN' : 'فا')),
        IconButton(
            icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: () => change(() => dark = !dark)),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        big(tr('درس جدید', 'New course'), Icons.auto_stories_outlined, pastels[0], () => editCourse(context)),
        const SizedBox(width: 12),
        big(tr('تکلیف جدید', 'New task'), Icons.edit_note, teal, () => editTask(context)),
      ]),
      card(Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        for (final s in [
          (open.length, tr('تکلیف باز', 'Open')),
          (open.where((t) => daysLeft(t) < 0).length, tr('عقب‌افتاده', 'Overdue')),
          (courses.length, tr('درس', 'Courses')),
        ])
          Column(children: [
            Text('${s.$1}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            Text(s.$2, style: const TextStyle(fontSize: 12)),
          ]),
      ])),
      weekStrip(),
      title(tr('کلاس‌های امروز', "Today's classes")),
      if (today.isEmpty) card(Text(tr('امروز کلاسی نداری 🌿', 'No classes today 🌿')), color: pastels[3]),
      for (final c in today) courseCard(context, c),
      title(tr('ددلاین‌های نزدیک', 'Upcoming deadlines')),
      if (open.isEmpty) card(Text(tr('تکلیف بازی نداری ✨', 'Nothing due ✨')), color: pastels[1]),
      for (final t in open.take(3)) taskCard(context, t),
    ];
  }

  Widget courseCard(BuildContext context, Map<String, dynamic> c) => card(
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              Text([c['prof'], c['time'], c['room']].where((x) => x != '').join(' · '),
                  style: const TextStyle(fontSize: 12)),
              Text(
                  tr('${tasks.where((t) => t['course'] == c['id'] && t['done'] != true).length} تکلیف باز',
                      '${tasks.where((t) => t['course'] == c['id'] && t['done'] != true).length} open tasks'),
                  style: const TextStyle(fontSize: 12)),
            ]),
          ),
          IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => change(() => courses.remove(c))),
        ]),
        color: pastels[c['color']],
        onTap: () => editCourse(context, c),
      );

  List<Widget> courseList(BuildContext context) => [
        title(tr('درس‌های من', 'My courses')),
        if (courses.isEmpty) card(Text(tr('با + اولین درس را اضافه کن', 'Tap + to add a course'))),
        for (final c in courses) courseCard(context, c),
      ];

  List<Widget> taskList(BuildContext context) => [
        title(tr('تکالیف', 'Assignments')),
        Wrap(spacing: 8, children: [
          ChoiceChip(label: Text(tr('انجام‌نشده', 'Open')), selected: onlyOpen, onSelected: (_) => setState(() => onlyOpen = true)),
          ChoiceChip(label: Text(tr('همه', 'All')), selected: !onlyOpen, onSelected: (_) => setState(() => onlyOpen = false)),
        ]),
        const SizedBox(height: 12),
        for (final t in sortedTasks.where((t) => !onlyOpen || t['done'] != true)) taskCard(context, t),
      ];

  Widget input(TextEditingController c, String label) =>
      TextField(controller: c, decoration: InputDecoration(labelText: label));

  Future<bool> dialog(BuildContext context, String head, List<Widget> Function(StateSetter) body) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, set) => AlertDialog(
            title: Text(head),
            content: SizedBox(
                width: 400,
                child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: body(set)))),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('لغو', 'Cancel'))),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('ذخیره', 'Save'))),
            ],
          ),
        ),
      ) ??
      false;

  Future<void> editCourse(BuildContext context, [Map<String, dynamic>? old]) async {
    final name = TextEditingController(text: old?['name']),
        prof = TextEditingController(text: old?['prof']),
        time = TextEditingController(text: old?['time']),
        room = TextEditingController(text: old?['room']);
    final days = Set<int>.from(old?['days'] ?? []);
    var color = (old?['color'] ?? courses.length % pastels.length) as int;
    const week = [6, 7, 1, 2, 3, 4, 5];
    final names = fa ? ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'] : ['Sa', 'Su', 'Mo', 'Tu', 'We', 'Th', 'Fr'];
    final ok = await dialog(context, tr('درس', 'Course'), (set) => [
          input(name, tr('نام درس', 'Course name')),
          input(prof, tr('نام استاد', 'Professor')),
          input(time, tr('ساعت کلاس', 'Class time')),
          input(room, tr('محل کلاس', 'Location')),
          const SizedBox(height: 10),
          Wrap(spacing: 4, children: [
            for (var i = 0; i < 7; i++)
              FilterChip(
                  label: Text(names[i]),
                  selected: days.contains(week[i]),
                  onSelected: (v) => set(() => v ? days.add(week[i]) : days.remove(week[i]))),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            for (var i = 0; i < pastels.length; i++)
              GestureDetector(
                  onTap: () => set(() => color = i),
                  child: CircleAvatar(
                      backgroundColor: pastels[i], child: color == i ? const Icon(Icons.check, color: ink) : null)),
          ]),
        ]);
    if (!ok || name.text.trim().isEmpty) return;
    change(() {
      final c = old ?? <String, dynamic>{'id': DateTime.now().toIso8601String()};
      c.addAll({'name': name.text.trim(), 'prof': prof.text, 'time': time.text, 'room': room.text, 'days': days.toList(), 'color': color});
      if (old == null) courses.add(c);
    });
  }

  Future<void> editTask(BuildContext context, [Map<String, dynamic>? old]) async {
    final head = TextEditingController(text: old?['title']);
    var due = old == null ? DateTime.now() : DateTime.parse(old['due']);
    String? course = old?['course'];
    var high = old?['high'] == true;
    final ok = await dialog(context, tr('تکلیف', 'Assignment'), (set) => [
          input(head, tr('عنوان', 'Title')),
          const SizedBox(height: 10),
          Wrap(spacing: 6, children: [
            for (final c in courses)
              ChoiceChip(
                  label: Text(c['name']),
                  selected: course == c['id'],
                  onSelected: (_) => set(() => course = c['id'])),
          ]),
          TextButton.icon(
              icon: const Icon(Icons.event),
              label: Text(dateText(due.toIso8601String())),
              onPressed: () async {
                final d = await showDatePicker(
                    context: context, initialDate: due, firstDate: DateTime(2020), lastDate: DateTime(2040));
                if (d != null) set(() => due = d);
              }),
          SwitchListTile(title: Text(tr('مهم', 'High priority')), value: high, onChanged: (v) => set(() => high = v)),
        ]);
    if (!ok || head.text.trim().isEmpty) return;
    change(() {
      final t = old ?? <String, dynamic>{'done': false};
      t.addAll({'title': head.text.trim(), 'course': course, 'due': due.toIso8601String(), 'high': high});
      if (old == null) tasks.add(t);
    });
  }

  // ---------- امتحانات ----------
  List<Widget> examList(BuildContext context) {
    String key(Map c) => c['exam']?['date'] ?? '9999';
    final list = [...courses]..sort((a, b) => key(a).compareTo(key(b)));
    return [
      title(pageName(3)),
      if (list.isEmpty) card(Text(tr('اول از صفحه‌ی درس‌ها یک درس اضافه کن', 'Add a course first'))),
      for (final c in list)
        card(
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                if (c['exam'] == null)
                  Text(tr('امتحانی ثبت نشده، برای افزودن لمس کن', 'No exam, tap to add'),
                      style: const TextStyle(fontSize: 12))
                else ...[
                  Text('${dateText(c['exam']['date'])} · ${c['exam']['time']} · ${c['exam']['room']}',
                      style: const TextStyle(fontSize: 12)),
                  Text(countdown(c['exam']['date']), style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ]),
            ),
            if (c['exam'] != null)
              IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => change(() => c.remove('exam'))),
          ]),
          color: pastels[c['color']],
          onTap: () => editExam(context, c),
        ),
    ];
  }

  String countdown(String date) {
    final n = daysLeft({'due': date});
    if (n < 0) return tr('برگزار شد', 'Finished');
    if (n == 0) return tr('امروز است!', 'Today!');
    return tr('$n روز مانده', '$n days left');
  }

  Future<void> editExam(BuildContext context, Map<String, dynamic> c) async {
    final old = c['exam'];
    var date = old == null ? DateTime.now() : DateTime.parse(old['date']);
    final time = TextEditingController(text: old?['time']), room = TextEditingController(text: old?['room']);
    final ok = await dialog(context, c['name'], (set) => [
          TextButton.icon(
              icon: const Icon(Icons.event),
              label: Text(dateText(date.toIso8601String())),
              onPressed: () async {
                final d = await showDatePicker(
                    context: context, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2040));
                if (d != null) set(() => date = d);
              }),
          input(time, tr('ساعت امتحان', 'Time')),
          input(room, tr('محل برگزاری', 'Location')),
        ]);
    if (ok) change(() => c['exam'] = {'date': date.toIso8601String(), 'time': time.text, 'room': room.text});
  }

  // ---------- جزوه‌ها ----------
  String query = '';
  String? noteCourse;

  List<Widget> noteList(BuildContext context) {
    bool match(Map n) =>
        (noteCourse == null || n['course'] == noteCourse) &&
        '${n['title']} ${n['body']} ${(n['checks'] as List).map((c) => c['text']).join(' ')}'
            .toLowerCase()
            .contains(query.toLowerCase());
    final list = notes.where(match).toList()
      ..sort((a, b) {
        if (a['pin'] != b['pin']) return a['pin'] ? -1 : 1;
        return (b['date'] as String).compareTo(a['date']);
      });
    return [
      title(pageName(5)),
      TextFormField(
          initialValue: query,
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr('جست‌وجو', 'Search')),
          onChanged: (v) => setState(() => query = v)),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 4, children: [
        ChoiceChip(
            label: Text(tr('همه', 'All')), selected: noteCourse == null, onSelected: (_) => setState(() => noteCourse = null)),
        for (final c in courses)
          ChoiceChip(
              label: Text(c['name']),
              selected: noteCourse == c['id'],
              onSelected: (_) => setState(() => noteCourse = c['id'])),
      ]),
      const SizedBox(height: 12),
      if (list.isEmpty) card(Text(tr('جزوه‌ای پیدا نشد. با + بساز', 'No notes. Tap + to write one'))),
      for (final n in list)
        card(
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(n['title'] == '' ? tr('بدون عنوان', 'Untitled') : n['title'],
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                if (n['body'] != '') Text(n['body'], maxLines: 2, overflow: TextOverflow.ellipsis),
                Text('${courseName(n['course'])} · ${dateText(n['date'])}', style: const TextStyle(fontSize: 12)),
              ]),
            ),
            IconButton(
                icon: Icon(n['pin'] ? Icons.push_pin : Icons.push_pin_outlined),
                onPressed: () => change(() => n['pin'] = !n['pin'])),
            IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => change(() => notes.remove(n))),
          ]),
          onTap: () => openNote(context, n),
        ),
    ];
  }

  Future<void> openNote(BuildContext context, [Map<String, dynamic>? old]) async {
    final note = old ??
        <String, dynamic>{
          'title': '',
          'body': '',
          'course': noteCourse,
          'date': DateTime.now().toIso8601String(),
          'pin': false,
          'checks': [],
        };
    await Navigator.push(context, MaterialPageRoute(builder: (_) => NoteEditor(note)));
    setState(() {});
  }

  // ---------- تایمر مطالعه ----------
  Timer? ticker;
  int seconds = 0; // زمان سپری‌شده‌ی بازه‌ی فعلی
  int before = 0;
  DateTime? startedAt;
  bool pomodoro = false, onBreak = false;
  String? studyCourse;

  int get limit => (onBreak ? 5 : 25) * 60;

  @override
  void dispose() {
    ticker?.cancel();
    super.dispose();
  }

  void startTimer() {
    startedAt = DateTime.now();
    before = seconds;
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => seconds = before + DateTime.now().difference(startedAt!).inSeconds);
      if (pomodoro && seconds >= limit) {
        pauseTimer();
        if (!onBreak) logSession(limit);
        setState(() {
          onBreak = !onBreak;
          seconds = 0;
        });
      }
    });
    setState(() {});
  }

  void pauseTimer() {
    ticker?.cancel();
    setState(() => ticker = null);
  }

  void logSession(int sec) =>
      change(() => sessions.add({'course': studyCourse, 'sec': sec, 'date': DateTime.now().toIso8601String()}));

  void stopTimer() {
    pauseTimer();
    if (!onBreak && seconds > 0) logSession(seconds);
    setState(() {
      seconds = 0;
      onBreak = false;
    });
  }

  String clock(int s) =>
      '${s >= 3600 ? '${s ~/ 3600}:' : ''}${(s ~/ 60 % 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  int studied(int days) => sessions
      .where((x) => -daysLeft({'due': x['date']}) < days)
      .fold(0, (a, x) => a + (x['sec'] as int));

  List<Widget> timerPage() {
    final running = ticker != null;
    return [
      title(pageName(7)),
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final c in courses)
          ChoiceChip(
              label: Text(c['name']),
              selected: studyCourse == c['id'],
              onSelected: running || seconds > 0 ? null : (_) => setState(() => studyCourse = c['id'])),
      ]),
      SwitchListTile(
          title: Text(tr('پومودورو (۲۵ + ۵ دقیقه)', 'Pomodoro (25 + 5 min)')),
          value: pomodoro,
          onChanged: running || seconds > 0
              ? null
              : (v) => setState(() {
                    pomodoro = v;
                    onBreak = false;
                  })),
      card(
        Column(children: [
          Text(onBreak ? tr('استراحت ☕', 'Break ☕') : tr('مطالعه 📚', 'Focus 📚')),
          const SizedBox(height: 16),
          SizedBox(
            width: 200,
            height: 200,
            child: Stack(fit: StackFit.expand, children: [
              CircularProgressIndicator(
                  value: pomodoro ? seconds / limit : (seconds % 60) / 60,
                  strokeWidth: 12,
                  color: pastels[0],
                  backgroundColor: Colors.white24),
              Center(
                child: Text(clock(pomodoro ? limit - seconds : seconds),
                    style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold)),
              ),
            ]),
          ),
          const SizedBox(height: 18),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: pastels[0], foregroundColor: ink),
                onPressed: running ? pauseTimer : startTimer,
                icon: Icon(running ? Icons.pause : Icons.play_arrow, color: ink),
                label: Text(running ? tr('توقف', 'Pause') : seconds > 0 ? tr('ادامه', 'Resume') : tr('شروع', 'Start'))),
            IconButton(tooltip: tr('پایان و ذخیره', 'Stop & save'), icon: const Icon(Icons.stop), onPressed: stopTimer),
            IconButton(
                tooltip: tr('از نو', 'Reset'),
                icon: const Icon(Icons.refresh),
                onPressed: () {
                  pauseTimer();
                  setState(() => seconds = 0);
                }),
          ]),
        ]),
        color: teal,
      ),
      card(Text(tr('امروز: ${clock(studied(1))}     هفت روز اخیر: ${clock(studied(7))}',
          'Today: ${clock(studied(1))}     Last 7 days: ${clock(studied(7))}'))),
      title(tr('تاریخچه', 'History')),
      for (final x in sessions.reversed.take(20))
        card(Row(children: [
          Expanded(child: Text('${courseName(x['course'])} · ${dateText(x['date'])}')),
          Text(clock(x['sec'])),
          IconButton(icon: const Icon(Icons.close, size: 16), onPressed: () => change(() => sessions.remove(x))),
        ])),
    ];
  }

}

class NoteEditor extends StatefulWidget {
  const NoteEditor(this.note, {super.key});
  final Map<String, dynamic> note;
  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  Map<String, dynamic> get n => widget.note;

  // ذخیره‌ی خودکار بعد از هر تغییر
  void auto(VoidCallback f) {
    setState(f);
    if (!notes.contains(n)) notes.add(n);
    save();
  }

  TextDirection dir(String s) {
    if (s.isEmpty) return fa ? TextDirection.rtl : TextDirection.ltr;
    return RegExp(r'^[^A-Za-z]*[\u0600-\u06FF]').hasMatch(s) ? TextDirection.rtl : TextDirection.ltr;
  }

  Widget field(Map m, String key, String hint, {int? lines = 1, TextStyle? style}) => TextFormField(
        key: ValueKey('${identityHashCode(m)}$key'),
        initialValue: m[key],
        maxLines: lines,
        style: style,
        textDirection: dir(m[key]),
        decoration: InputDecoration(hintText: hint, border: InputBorder.none),
        onChanged: (v) => auto(() => m[key] = v),
      );

  @override
  Widget build(BuildContext context) {
    final checks = n['checks'] as List;
    return Scaffold(
      appBar: AppBar(title: Text(tr('ذخیره‌ی خودکار', 'Auto saved'), style: const TextStyle(fontSize: 14))),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        field(n, 'title', tr('عنوان', 'Title'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final c in courses)
            ChoiceChip(
                label: Text(c['name']), selected: n['course'] == c['id'], onSelected: (_) => auto(() => n['course'] = c['id'])),
        ]),
        field(n, 'body', tr('جزوه‌ات را بنویس…', 'Write your note…'), lines: null),
        const Divider(),
        for (final c in checks)
          Row(key: ObjectKey(c), children: [
            Checkbox(value: c['done'], onChanged: (v) => auto(() => c['done'] = v)),
            Expanded(
                child: field(c, 'text', tr('مورد', 'Item'),
                    style: TextStyle(decoration: c['done'] ? TextDecoration.lineThrough : null))),
            IconButton(icon: const Icon(Icons.close, size: 16), onPressed: () => auto(() => checks.remove(c))),
          ]),
        TextButton.icon(
            icon: const Icon(Icons.add),
            label: Text(tr('مورد چک‌لیست', 'Checklist item')),
            onPressed: () => auto(() => checks.add({'text': '', 'done': false}))),
      ]),
    );
  }
}
